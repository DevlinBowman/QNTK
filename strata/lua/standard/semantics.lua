-- Project public input constraints from authoring declarations. Keep dynamic
-- predicates, private checks and execution in the rulebook.
local sequence=require("lua.sequence")
local schema=require("lua.inputs")
local M={}
local Symbol=require("lua.symbol")

local function parameter(value)
    if type(value)=="table" and value.op=="arg" then return value.name end
end

local function comparison(expr)
    local left,right=unpack(expr.inputs)
    if type(left)=="number" and parameter(right) then
        return {parameter=right.name,minimum=left+1}
    end
    if type(right)=="number" and parameter(left) then
        return {parameter=left.name,maximum=right-1}
    end
end

local function constraint(expr)
    if type(expr)~="table" then return end
    if expr.op=="lt" then return comparison(expr) end
    if expr.op~="call" then return end
    local args=expr.inputs
    if #args==1 and parameter(args[1]) then
        return {parameter=args[1].name,concept=Symbol.name(expr.name)}
    end
    if #args==2 and parameter(args[1]) and parameter(args[2]) then
        return {parameter=args[2].name,relation=Symbol.name(expr.name),origin=args[1].name}
    end
end

-- Keep declared constraints alongside their compiled checks. Rebinding a
-- check changes the parameter names, not the predicate or its authority.
function M.requirement(test)
    if test.bound then return test.bound.description end
    if not (test.concept or test.relation) then return constraint(test[2]) end
    return {parameter=test.parameter,concept=test.concept and Symbol.name(test.concept,"Concept"),
        relation=test.relation and Symbol.name(test.relation,"Relation"),
        origin=parameter(test.origin)}
end

-- A derived expression supplies no caller parameter. In particular a
-- container owner read from a host does not make the host that owner.
function M.bind(step,args)
    local names={}
    for i,key in ipairs(schema.parameters(step.params)) do
        names[key]=parameter(args[i])
    end
    local source=step.description
    local target=names[step.parameter]
    if not source or not names[source.parameter] then return target end
    local item={parameter=names[source.parameter],origin=names[source.origin],
        concept=source.concept,relation=source.relation,minimum=source.minimum,maximum=source.maximum}
    return target,item
end

function M.requirements(steps)
    local out={}
    for _,step in ipairs(steps) do out[#out+1]=step.description end
    return out
end

local function add(inputs,item,public)
    if not item then return end
    local slot=inputs[item.parameter]
    if not slot then return end
    local definition=public[item.concept or item.relation]
    if slot.type=="ref" and definition then
        if item.concept and definition.category=="concept" then
            table.insert(slot.concepts,item.concept)
        elseif item.relation and definition.category=="relation" then
            table.insert(slot.relations,{name=item.relation,origin=item.origin})
        end
    elseif slot.type=="int" then
        if item.minimum then slot.minimum=math.max(slot.minimum or item.minimum,item.minimum) end
        if item.maximum then slot.maximum=math.min(slot.maximum or item.maximum,item.maximum) end
    end
end

local function details(row,def,public)
    local inputs={}
    row.inputs={}
    for name,kind in schema.signature(row.params) do
        local slot={name=name,type=kind,required=true,concepts={},relations={}}
        inputs[name]=slot
        table.insert(row.inputs,slot)
    end
    row.category=def.category or def.scope
    for _,key in ipairs({"extends","from","to"}) do
        local predicate=public[def[key]]
        if predicate and predicate.category=="concept" then row[key]=predicate.name end
    end
    for _,item in ipairs(def.requirements or {}) do add(inputs,item,public) end
    -- Only unconditional entry guards are evidence. Never walk branches,
    -- loops, calls or checks that follow mutation or intervention.
    for _,step in ipairs(sequence(def.body or {},"program steps")) do
        if type(step)~="table" or (step.op~="available" and step.op~="require") then break end
        add(inputs,constraint(step.inputs[1]),public)
    end
end

function M.describe(book,rows)
    local public,decisions,before={},{},{}
    for _,rule in ipairs(book.rules or {}) do
        if rule.phase=="before" then before[rule.on]=true end
    end
    for _,def in ipairs(book.definitions) do
        if def.exported then
            public[def.name]=def
            if def.decisionFor then decisions[def.decisionFor]=def.name end
        end
    end
    for _,row in ipairs(rows) do
        details(row,public[row.name],public)
        row.allowed=decisions[row.name]
        -- A before rule may amend an argument. Bounds then describe the
        -- effective value and cannot safely reject the requested literal.
        row.mayAmend=before[row.name] or false
    end
end
return M
