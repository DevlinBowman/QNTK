-- Walk the admitted instruction stream once for each consumer. Nested operands
-- and statement lists select the same compact form before grouping or emitting.
local sequence=require("lua.sequence")
local Symbol=require("lua.symbol")
local packets=require("lua.authoring.packets")
local A={}
local function node(op, name, inputs, member, value)
    return { op = op, name = name, inputs = inputs, member = member, value = value }
end

local function literal(value)
    if type(value) == "number" then return node("int", nil, nil, nil, value) end
    if type(value) == "boolean" then return node("bool", nil, nil, nil, value and 1 or 0) end
    assert(type(value) == "table" and value.op, "expected a Strata expression")
    return value
end

-- A scalar copied from a declaration keeps its source through inspection.
-- Lowering emits the same instruction as a handwritten literal.
function A.constant(symbol,field)
    assert(Symbol.is(symbol) and type(field)=="string","expected a declared constant")
    local value=symbol[field]
    local integer=type(value)=="number" and value%1==0 and value>=-2147483648 and value<=2147483647
    assert(integer or type(value)=="boolean","expected integer or boolean at "..symbol.id.."."..field)
    local token=literal(value)
    token.constant,token.property=symbol,field
    return token
end

A.node=node

local function selected(expression,compiled)
    if compiled=="compact" and type(expression)=="table" and expression.reduction then
        return expression.reduction
    end
    return expression
end

-- Inspection, verification and lowering follow the same operand and body
-- order. Only lowering supplies a grouping policy for executable outputs.
local walk

local function body(steps,inspect,compiled,group)
    if compiled=="compact" then
        local active={}
        for i,step in ipairs(steps) do active[i]=selected(step,compiled) end
        steps=active
    end
    local i=1
    while i<=#steps do
        local last,key
        if group then last,key=group(steps,i) end
        if last then inspect(node("packet",key)) end
        for j=i,last or i do walk(steps[j],inspect,compiled,group) end
        if last then inspect(node("end")) end
        i=(last or i)+1
    end
end

function walk(expression,inspect,compiled,group)
    if not compiled and Symbol.bound(expression) then return end
    local token=literal(expression)
    -- Only this walk emits block delimiters and verified packet boundaries.
    if token.op=="packet" or token.op=="end" then
        error("reserved compiler instruction "..token.op,0)
    end
    if token.undertaking and group==false then
        error("undertaking requires a mutable operation body",0)
    end
    if compiled and token.constant~=nil then
        local expected=A.constant(token.constant,token.property)
        assert(expected.op==token.op and expected.value==token.value,
            "changed constant "..token.constant.id.."."..token.property)
    end
    for _,child in ipairs(sequence(token.inputs or {},"instruction inputs")) do
        walk(selected(child,compiled),inspect,compiled,group)
    end
    inspect(token)
    if not token.steps then return end
    -- Staged members publish together at the enclosing boundary.
    if group and (token.op=="batch" or token.op=="publication") then group=false end
    body(sequence(token.steps,"nested steps"),inspect,compiled,group)
    if compiled then inspect(node("end")) end
end

function A.visit(steps,inspect)
    body(sequence(steps,"program steps"),inspect,false)
end

function A.instructions(steps,compact,inspect,group)
    body(sequence(steps,"program steps"),inspect,compact and "compact" or true,group)
end

function A.body(item,compact)
    return compact and item.reduction and item.reduction.body or item.body
end

-- Resolve only the outgoing instruction. A card can reuse its expression
-- tree in another declaration scope with different local bindings.
local function instruction(token,owners)
    if token.op=="measure" and owners then
        for _,key in ipairs(token.boundaries or {}) do Symbol.resolve(owners,key) end
    end
    if token.constant~=nil then
        local result=node(token.op,nil,nil,nil,token.value)
        result.applicationSite=token.applicationSite
        return result
    end
    local member=token.member
    if Symbol.is(member) then member=(Symbol.replacement(token,owners) or member).name end
    if token.programOwner then
        Symbol.target(owners,token)
        local result=node(token.op,token.name,token.inputs,member,token.value)
        result.sourceUse,result.applicationSite=token.sourceUse,token.applicationSite
        return result
    end
    if not Symbol.is(token.name) and member==token.member then return token end
    local copy={}
    for k,v in pairs(token) do copy[k]=v end
    if Symbol.is(token.name) then copy.name=Symbol.target(owners,token).name end
    copy.member=member
    return copy
end

-- Standalone lowering preserves explicit boundaries. Admission additionally
-- supplies the published applications, or disables groups in read-only code and rules.
function A.lower(steps,owners,compact,records,item)
    local group=not item or (not item.phase and item.kind~="query")
    if group then group=packets(records,item) end
    local out={}
    local function emit(token) out[#out+1]=instruction(token,owners) end
    A.instructions(steps,compact,emit,group)
    return out
end

return A
