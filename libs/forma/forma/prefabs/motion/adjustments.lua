-- Describe the numeric parameters a recipe can vary independently. Use
-- the same property validation as component authors and omit scripted inputs.
local F = require("forma")
local Adjustments = {}

function Adjustments.describe(spec)
    local result = {}
    for name,rule in pairs(spec.fields or {}) do
        local value = spec.options[name]
        if value==nil then value = spec.defaults[name] end
        if type(value)=="number" then
            result[name] = {
                type="number",unit=rule.unit,min=rule.min,max=rule.max,
                exclusiveMin=rule.exclusiveMin,exclusiveMax=rule.exclusiveMax,
                default=spec.defaults[name],value=value,explicit=spec.options[name]~=nil,
            }
        end
    end
    return result
end

local function check(name,value,rule)
    F.number {default=value,min=rule.min,max=rule.max}
    if rule.exclusiveMin then assert(value>rule.min,name.." must exceed "..rule.min) end
    if rule.exclusiveMax then assert(value<rule.max,name.." must be less than "..rule.max) end
end

function Adjustments.validate(spec,patch)
    local fields = Adjustments.describe(spec)
    for name,value in pairs(patch) do
        local rule = assert(fields[name],"unavailable motion parameter "..tostring(name))
        check(name,value,rule)
    end
end

-- Declarations and scripts can bypass the adjustment panel. Check the
-- same bounds before a clip can acquire any presentation channels.
function Adjustments.checkValues(fields,settings)
    for name,rule in pairs(fields) do check(name,settings[name],rule) end
end

return Adjustments
