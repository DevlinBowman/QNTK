-- Allocate declaration inputs once per fragment use. Rebind only references
-- to those exact handles, keeping shared definitions and caller inputs intact.
local S=require("lua.symbol")
local sequence=require("lua.sequence")

local function allocate(used,base)
    local key,n=base,1
    while used[key] do
        n=n+1
        key=base.."_"..n
    end
    used[key]=true
    return key
end

local function replace(value,aliases)
    if type(value)~="table" or S.is(value) then return value end
    if S.bound(value) then
        local binding=aliases[value]
        assert(binding~=false,"ambiguous fragment binding "..value.name)
        return binding or value
    end
    local result
    for key,item in pairs(value) do
        local updated=replace(item,aliases)
        if updated~=item then
            if not result then
                result={}
                for k,v in pairs(value) do result[k]=v end
            end
            result[key]=updated
        end
    end
    return result or value
end

local function instance(binding,name,earlier,aliases)
    local original=S.fields(binding)
    local fields=replace(original,aliases)
    local changed=fields~=original
    for _,key in ipairs({"anchor","source","exclude"}) do
        local prior=earlier[fields[key]]
        if prior and prior.name~=fields[key] then fields[key],changed=prior,true end
    end
    if name==binding.name and not changed then return binding end
    fields.result=nil
    return S.binding(name,binding.result,fields)
end

local function scope(used,visible,parent,inputs)
    local current={targets=inputs}
    function current.read(value) return replace(value,parent) end
    function current.child(targets)
        local earlier,inputs={},{}
        local aliases=setmetatable({},{__index=parent})
        for i,binding in ipairs(sequence(targets or {},"fragment targets")) do
            assert(S.bound(binding),"expected a target binding")
            local key=binding.name
            assert(not earlier[key],"duplicate fragment target "..key)
            local bound=instance(binding,allocate(used,key),earlier,aliases)
            inputs[i],earlier[key],aliases[binding]=bound,bound,bound
            -- Later operations may refer to a unique earlier declaration.
            -- A reused handle has no single meaning outside its instances.
            if visible[binding]==nil then visible[binding]=bound else visible[binding]=false end
        end
        return scope(used,visible,aliases,inputs)
    end
    return current
end

return function(reserved)
    local used,visible={},{}
    for _,input in ipairs(reserved or {}) do
        used[input.name]=true
        if S.bound(input) then visible[input]=input end
    end
    return scope(used,visible,visible,reserved)
end
