-- Use the same ordered integer choices for menus, local membership
-- and compiled Strata predicates. Keep gaps in sparse declarations.
local sequence = require("lua.sequence")
local a = require("lua.author")

local args = require("lua.authoring.arguments")
return args.call("S.Options",function(items,encode)
    local values,set = {},{}
    local low,high = math.huge,-math.huge
    for i,item in ipairs(sequence(items,"options")) do
        local value = item
        if encode then value = encode(item) end
        assert(type(value)=="number" and value%1==0 and value>=-2147483648 and value<=2147483647,
            "expected an integer option at "..i)
        assert(not set[value],"duplicate option "..value)
        values[i],set[value] = value,true
        low,high = math.min(low,value),math.max(high,value)
    end
    local options = {}
    function options:values()
        local copy = {}
        for i,value in ipairs(values) do copy[i] = value end
        return copy
    end
    function options:contains(value)
        return set[value]==true
    end
    function options:test(input)
        if #values>1 and high-low+1==#values then return a.between(input,low,high) end
        local result
        for _,value in ipairs(values) do
            local match = a.eq(input,value)
            result = result and a.either(result,match) or match
        end
        return result or false
    end
    return args.exports("options:",options,true)
end)
