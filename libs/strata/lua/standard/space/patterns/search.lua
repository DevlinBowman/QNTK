-- Derive a conservative set of candidate cells from command guards or a pair query.
-- Unknown means the whole grid. Only a necessary condition can narrow it.
local offsets = require("lua.standard.space.patterns.offsets").Offsets
local symbol = require("lua.symbol")
local args = require("lua.authoring.arguments")
local bounds = require("lua.standard.space.patterns.bounds")
local difference = require("lua.symbol.difference")
local a = require("lua.author")

-- Read only guards before a command can change the state. A later guard
-- could be testing a different origin, orientation or occupancy.
local function guards(body)
    local test = true
    for _,step in ipairs(body) do
        if step.op=="require" then
            test = a.both(test,step.inputs[1])
        elseif step.op~="let" then break end
    end
    return test
end

local function predicates(book,operation)
    local owners = symbol.programs(book.definitions)
    local name = symbol.programName(owners,operation)
    local out,root = {},nil
    for _,d in ipairs(book.definitions) do
        if d.name==name then root = d end
        if d.kind=="query" and d.result=="bool" and d.params=="source:ref target:ref"
            and not d.reduction and #d.body==1 and d.body[1].op=="return" then
            out[d.name] = d.body[1].inputs[1]
        end
    end
    assert(root,"unknown grid search operation "..name)
    assert(root.kind=="command" or (root.kind=="query" and root.result=="bool"),
        "expected a command or boolean query")
    local fields = {}
    for key,kind in require("lua.inputs").signature(root.params) do fields[key]=kind end
    assert(fields.source=="ref" and fields.target=="ref","expected source and target references")
    if root.kind=="command" then out[name] = guards(root.body) end
    for _,rule in ipairs(book.rules or {}) do
        out[symbol.name(rule.on)] = nil
    end
    return function(reference) return out[symbol.programName(owners,reference)] end
end

local function combine(op,left,right)
    if op=="or" then
        if not left or not right then return nil end
        local union,seen = {},{}
        for _,group in ipairs({left,right}) do
            for _,pattern in ipairs(group) do
                if not seen[pattern] then
                    union[#union+1] = pattern
                    seen[pattern] = true
                end
            end
        end
        return union
    end
    if not left or (right and #right<#left) then return right end
    return left
end

-- Bind only the exact source expressions supplied by the host. An unfamiliar
-- orientation cannot be assumed to be a half turn.
local function coordinate(x,spec,sign)
    if type(x)=="number" then return x end
    if x==spec.orientation then return sign end
    if type(x)=="table" and x.op=="mul" and x.inputs[2]==spec.orientation
        and type(x.inputs[1])=="number" and sign then return x.inputs[1]*sign end
end

local function geometry(grid,bound,spec,sign)
    if bound.pattern then return {bound.pattern} end
    local points,seen = {},{}
    for _,p in ipairs(bound.points) do
        local x,y = coordinate(p[1],spec,sign),coordinate(p[2],spec,sign)
        if not x or not y or math.abs(x)>=grid.width or math.abs(y)>=grid.height then return nil end
        seen[x] = seen[x] or {}
        if not seen[x][y] then
            points[#points+1] = {x,y}
            seen[x][y] = true
        end
    end
    return {offsets("Search")(points)}
end

local function argument(node,name)
    return type(node)=="table" and node.op=="arg" and node.name==name
end

local function derive(grid,predicate,root,spec,code,sign)
    local active,results = {},{}
    local function visit(node,selector)
        if node==false then return {} end
        if type(node)~="table" or active[node] then return nil end
        local bound = bounds.get(grid,node)
        if bound and bound.selector then
            local localValue
            if not difference(bound.selector,spec.selector) then localValue = bound.localValue end
            return visit(bound.test,localValue)
        end
        if bound then return geometry(grid,bound,spec,sign) end
        local op,inputs = node.op,node.inputs
        if op=="eq" and code and type(inputs[2])=="number" and not difference(inputs[1],selector or spec.selector) then
            if inputs[2]~=code then return {} end
        elseif op=="call" and #inputs==2 and argument(inputs[1],"source") and argument(inputs[2],"target") then
            local test = predicate(node.name)
            if test==nil then return nil end
            if results[test]==nil then
                active[node] = true
                results[test] = visit(test) or false
                active[node] = nil
            end
            return results[test] or nil
        elseif op=="and" or op=="and_then" or op=="or" then
            local left = visit(inputs[1],selector)
            if op=="or" and not left then return nil end
            if op~="or" and left and #left==0 then return {} end
            local other = inputs[2]
            if op=="and_then" then other = node.steps[1] end
            return combine(op,left,visit(other,selector))
        end
        return nil
    end
    return visit(root)
end

return function(grid,book,operation,spec)
    spec = spec or {}
    for key in pairs(spec) do
        assert(key=="selector" or key=="orientation" or key=="query" or key=="items" or key=="when","unknown grid search field "..tostring(key))
    end
    local predicate = predicates(book,operation)
    local root = predicate(operation)
    if spec.query~=nil then
        return require("lua.standard.space.patterns.search_query")(grid,spec,function(code,sign)
            return derive(grid,predicate,root,spec,code,sign)
        end)
    end
    assert(spec.items==nil and spec.when==nil,"search alternatives and conditions require a query")
    local cache = {}
    return args.call("grid search",function(session,source,code,sign)
        assert(code==nil or (spec.selector and type(code)=="number"),"expected a selector binding")
        assert(sign==nil or (spec.orientation and (sign==1 or sign==-1)),"expected a half turn")
        local key = code or false
        local plans = cache[key]
        if not plans then
            plans = {}
            cache[key] = plans
        end
        local turn = sign or false
        if plans[turn]==nil then
            plans[turn] = derive(grid,predicate,root,spec,code,sign) or false
        end
        if not plans[turn] then
            assert(session:get(source,grid.marker)==1,"expected a source cell")
            return session:find(grid.marker,1)
        end
        return grid:candidateCells(session,source,plans[turn])
    end)
end
