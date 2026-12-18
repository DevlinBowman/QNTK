-- Show live constructor defaults without opening a window or maintaining
-- another parameter list. Pass a name fragment to filter the catalog.
local motion = require("forma.prefabs.motion")
local visual = require("forma.prefabs.visual")
local filter = (arg[1] or ""):lower()

local function keys(t)
    local result = {}
    for k in pairs(t) do result[#result+1] = k end
    table.sort(result)
    return result
end

local function describe(value)
    if type(value)=="function" then
        for name,curve in pairs(motion.ease) do
            if value==curve then return "ease."..name end
        end
        return "<function>"
    end
    if type(value)~="table" then return tostring(value) end
    if value.options then return describe(value:options()) end
    local fields = {}
    for _,k in ipairs(keys(value)) do
        fields[#fields+1] = k.."="..describe(value[k])
    end
    return "{ "..table.concat(fields,", ").." }"
end

local function show(prefix,library)
    for _,name in ipairs(keys(library)) do
        local item = library[name]
        local path = prefix.."."..name
        if type(item)=="table" and item.parameters and path:lower():find(filter,1,true) then
            print(path.." "..describe(item:parameters()))
        end
    end
end

show("motion",motion)
show("visual",visual)
