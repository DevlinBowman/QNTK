-- Follow public recipe options by use, so two references to the same
-- motion remain independently editable. Only detached values leave the host.
local motion = require("forma.prefabs.motion")
local Tree = {}

local function field(path,key)
    assert(type(key)=="string" and key:match("^[%a_][%w_]*$"),"invalid motion field")
    return path=="" and key or path.."."..key
end

local function inspect(item,path,seen)
    assert(not seen[item],"cyclic motion at "..path)
    seen[item] = true
    local options = item:options()
    local fields = item.adjustments and item:adjustments() or {}
    local node = {kind=motion.kind(item),fields=fields,children={}}
    for key,value in pairs(options) do
        if type(key)=="string" and motion.kind(value) then
            node.children[key] = inspect(value,field(path,key),seen)
        end
    end
    seen[item] = nil
    return node
end

function Tree.describe(item)
    assert(motion.kind(item),"expected a motion recipe")
    return inspect(item,"",{})
end

-- Rebuild from the original declaration every time. Resetting a field
-- restores inheritance, including any duration supplied by a parent.
local function rebuild(item,node,path,changes,remaining)
    local patch = {}
    for key in pairs(node.fields) do
        local id = field(path,key)
        if changes[id]~=nil then
            patch[key] = changes[id]
            remaining[id] = nil
        end
    end
    local options = item:options()
    for key,child in pairs(node.children) do
        local value = rebuild(options[key],child,field(path,key),changes,remaining)
        if value~=options[key] then patch[key] = value end
    end
    if not next(patch) then return item end
    if item.adjust then return item:adjust(patch) end
    return item:extend(patch)
end

function Tree.apply(base,changes)
    local remaining = {}
    for key in pairs(changes) do remaining[key] = true end
    local result = rebuild(base,Tree.describe(base),"",changes,remaining)
    if next(remaining) then error("unknown or read-only field "..tostring(next(remaining)),0) end
    return result
end

return Tree
