-- Validate authored values at setup, before a bad option can disappear
-- into generated rules. Keep ordered uses and nominal references intact.
local sequence = require("lua.sequence")
local Symbols = require("lua.standard.symbols")
local offsets = require("lua.standard.space.patterns.offsets")
local args = require("lua.authoring.arguments")
local kinds = setmetatable({},{__mode="k"})
local P = {offset=require("qntk.authoring.offset").check}

function P.integer(minimum,maximum)
    assert(type(minimum)=="number" and type(maximum)=="number" and minimum%1==0 and maximum%1==0
        and minimum>=-2147483648 and maximum<=2147483647 and minimum<=maximum,"invalid integer bounds")
    local range = {minimum=minimum,maximum=maximum}
    local function check(value,path)
        assert(type(value)=="number" and value%1==0 and value>=range.minimum and value<=range.maximum,
            path.." expected an integer from "..minimum.." to "..maximum)
        return value
    end
    kinds[check] = range
    return check
end

function P.bounds(check)
    local info = kinds[check]
    if info then return info.minimum,info.maximum end
end

-- Keep names, order, bounds and expression references together. Strata's
-- declaration route consumes the same requirements for preview and play.
function P.inputs(fields)
    local a = require("lua.author")
    local names,params,requires,values,byName = {},{},{},{},{}
    for key in pairs(fields) do
        assert(type(key)=="string" and key:match("^[%a_][%w_]*$"),"invalid input name")
        names[#names+1] = key
    end
    table.sort(names)
    for i,key in ipairs(names) do
        local low,high = P.bounds(fields[key])
        assert(low,"expected a bounded integer for "..key)
        local value = a.arg(key)
        params[i],values[i],byName[key] = key..":int",value,value
        requires[i] = {key,a.between(value,low,high),parameter=key,reason=key.." outside declared range"}
    end
    return {params=table.concat(params," "),requires=requires,values=values,byName=byName}
end

function P.pattern(width,height)
    return function(value,path)
        local points = Symbols.is(value,"Pattern") and value.offsets
        assert(points,path.." expected a set of offsets")
        offsets.validate(points,path)
        for _,point in ipairs(points) do
            assert(math.abs(point[1])<width and math.abs(point[2])<height,path.." offset outside the grid")
        end
        return value
    end
end

function P.oneOf(options)
    local allowed = {}
    for _,item in ipairs(sequence(options,"alternatives")) do
        assert(not allowed[item],"duplicate alternative")
        allowed[item] = true
    end
    return function(value,path)
        assert(allowed[value],path.." expected a declared alternative")
        return value
    end
end

function P.optional(check,default)
    local function optional(value,path)
        if value==nil then value = default end
        if value~=nil then return check(value,path) end
    end
    if default~=nil then kinds[optional] = kinds[check] end
    return optional
end

function P.many(check)
    return function(items,path)
        local values = {}
        for i,item in ipairs(sequence(items,path)) do
            local site = path.."["..i.."]"
            values[i] = check(item,site)
            assert(values[i]~=nil,site.." missing list value")
        end
        return values
    end
end

return args.exports("Q.Parameter.",P)
