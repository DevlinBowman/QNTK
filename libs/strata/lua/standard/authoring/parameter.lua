-- Validate authored values at setup, before a bad option can disappear
-- into generated rules. Keep ordered uses and nominal references intact.
local sequence = require("lua.sequence")
local Symbols = require("lua.standard.symbols")
local offsets = require("lua.standard.space.patterns.offsets")
local args = require("lua.authoring.arguments")
local snapshot = require("lua.symbol").snapshot
local constrain = require("lua.symbol.constraint")
local kinds = setmetatable({},{__mode="k"})
local P = {offset=offsets.check}

function P.integer(minimum,maximum)
    if minimum == nil and maximum == nil then
        minimum, maximum = -2147483648, 2147483647
    end
    assert(type(minimum)=="number" and type(maximum)=="number" and minimum%1==0 and maximum%1==0
        and minimum>=-2147483648 and maximum<=2147483647 and minimum<=maximum,"invalid integer bounds")
    local range = {kind="integer",minimum=minimum,maximum=maximum,literal="integer"}
    local function check(value,path)
        return constrain(range,value,path)
    end
    kinds[check] = range
    return check
end

-- Role annotations preserve the original converter and bounds. Setup
-- scalars remain available to the builder without creating runtime slots.
function P.role(role,check)
    assert(role=="setup" or role=="cost" or role=="argument","unknown parameter role")
    local info = P.describe(check)
    assert(info.literal,"expected a scalar parameter")
    assert(not info.role,"parameter already has a role")
    info.role = role
    local function validate(value,path) return check(value,path) end
    kinds[validate] = info
    return validate
end

function P.bounds(check)
    local info = kinds[check]
    if info and not info.omittable then return info.minimum,info.maximum end
end

-- Public inspection and executable slot selection read the same checks.
-- A custom Lua validator stays opaque unless its constructor supplied facts.
function P.describe(check)
    assert(type(check)=="function","expected a parameter check")
    return snapshot(kinds[check] or {kind="custom"})
end

-- Keep names, order, bounds and expression references together. Strata's
-- declaration route consumes the same requirements for preview and play.
function P.inputs(fields)
    local a = require("lua.author")
    local names,params,requires,values,byName,original = {},{},{},{},{},{}
    for key in pairs(fields) do
        assert(type(key)=="string" and key:match("^[%a_][%w_]*$"),"invalid input name")
        names[#names+1] = key
    end
    table.sort(names)
    for i,key in ipairs(names) do
        assert(P.describe(fields[key]).role~="setup",key.." is a setup parameter")
        local low,high = P.bounds(fields[key])
        assert(low,"expected a bounded integer for "..key)
        local value = a.arg(key)
        params[i],values[i],byName[key] = key..":int",value,value
        local reason=key.." outside declared range"
        requires[i] = {key,a.between(value,low,high),parameter=key,reason=reason}
        original[i] = a.guard(a.between(a.original(key),low,high),reason,key)
    end
    return {params=table.concat(params," "),requires=requires,values=values,byName=byName,original=original}
end

function P.pattern(width,height)
    local function check(value,path)
        local points = Symbols.is(value,"Pattern") and value.offsets
        assert(points,path.." expected a set of offsets")
        offsets.validate(points,path)
        for _,point in ipairs(points) do
            assert(math.abs(point[1])<width and math.abs(point[2])<height,path.." offset outside the grid")
        end
        return value
    end
    kinds[check]={kind="pattern",width=width,height=height}
    return check
end

local function scalar(item)
    if type(item)=="boolean" then return "boolean" end
    if type(item)=="number" and item%1==0 and item>=-2147483648 and item<=2147483647 then
        return "integer"
    end
end

function P.oneOf(options)
    local choices = sequence(options,"alternatives")
    local allowed,kind = {},scalar(choices[1])
    for _,item in ipairs(choices) do
        assert(not allowed[item],"duplicate alternative")
        allowed[item] = true
        if scalar(item)~=kind then kind=nil end
    end
    local rule = {kind="oneOf",choices=snapshot(choices),literal=kind}
    local function check(value,path)
        if kind then return constrain(rule,value,path) end
        assert(allowed[value],path.." expected a declared alternative")
        return value
    end
    kinds[check]=rule
    return check
end

function P.optional(check,default)
    local function optional(value,path)
        if value==nil then value = default end
        if value~=nil then return check(value,path) end
    end
    local info = P.describe(check)
    info.optional,info.default,info.omittable = true,snapshot(default),default==nil
    kinds[optional] = info
    return optional
end

function P.many(check)
    local function many(items,path)
        local values = {}
        for i,item in ipairs(sequence(items,path)) do
            local site = path.."["..i.."]"
            values[i] = check(item,site)
            assert(values[i]~=nil,site.." missing list value")
        end
        return values
    end
    kinds[many]={kind="many",item=P.describe(check)}
    return many
end

function P.text(value, path)
    assert(type(value) == "string", (path or "value") .. " expected text")
    return require("lua.native_text")(value)
end

function P.action(value, path)
    assert(Symbols.is(value, "Action"), (path or "value") .. " expected an Action declaration")
    return value
end

args.exports("S.Parameter.",P)
kinds[P.text] = {kind = "text"}
kinds[P.action] = {kind = "Action"}
kinds[P.offset]={kind="offset"}
return P
