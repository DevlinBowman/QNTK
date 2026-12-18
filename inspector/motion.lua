-- Own one development session for a named attachment on a mounted Forma
-- visit. Keep the original recipe for reset and publish only complete edits.
local motion = require("forma.prefabs.motion")
local Tree = require("inspector.motion.tree")
local Motion = {}

function Motion.kind(owner,name)
    return motion.kind(owner:behavior(name))
end

function Motion.names(owner)
    local names = {}
    for _,name in ipairs(owner:behavior_names()) do
        if Motion.kind(owner,name) then names[#names+1]=name end
    end
    return names
end

-- Return a detached list. Resolve a click again through the hosted UI so
-- a display key or an array index never authorizes a write to another visit.
function Motion.discover(ui)
    local items = {}
    for _,region in ipairs(ui:regions("action") or {}) do
        local owner = region.owner
        for _,name in ipairs(Motion.names(owner)) do
            items[#items+1] = {
                key=region.key,occurrence=region.occurrence,name=name,kind=Motion.kind(owner,name),
            }
        end
    end
    return items
end

local function copy(values)
    local result = {}
    for key,value in pairs(values) do result[key] = value end
    return result
end

local function commands(editor)
    function editor:set(path,value)
        if type(path)~="string" or type(value)~="number" then return nil,"expected a path and number" end
        local state,issue = self:inspect()
        if not state then return nil,issue end
        state.overrides[path] = value
        return self:apply(state.overrides)
    end

    function editor:reset(path)
        if path==nil then return self:apply({}) end
        local state,issue = self:inspect()
        if not state then return nil,issue end
        if state.overrides[path]==nil then return nil,"no override" end
        state.overrides[path] = nil
        return self:apply(state.overrides)
    end
    return editor
end

function Motion.open(owner,name)
    if not owner:alive() then return nil,"retired visit" end
    local base = owner:behavior(name)
    if not motion.kind(base) then return nil,"expected a motion recipe" end
    local active,changes = base,{}
    local editor = {}

    function editor:current()
        return owner:alive() and owner:behavior(name)==active
    end

    function editor:inspect()
        if not self:current() then return nil,"stale attachment" end
        return {name=name,tree=Tree.describe(active),overrides=copy(changes)}
    end

    function editor:apply(values)
        if not self:current() then return nil,"stale attachment" end
        if type(values)~="table" or getmetatable(values)~=nil then return nil,"expected numeric overrides" end
        for path,value in pairs(values) do
            if type(path)~="string" or type(value)~="number" then return nil,"expected numeric overrides" end
        end
        local ok,result = pcall(Tree.apply,base,values)
        if not ok then return nil,result end
        if not owner:replace_behavior(name,active,result) then return nil,"stale attachment" end
        active,changes = result,copy(values)
        return true
    end

    return commands(editor)
end

return Motion
