-- Fill named structural parts without inheriting the previous body's inputs.
-- A component or keyed child owns a separate namespace for its own slots.
local Structure = require("forma.authoring.structure")
local Slots = {}

local function copy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = v end
    return out
end

local function populate(children, pending, path)
    local result = {}
    for i, entry in ipairs(children) do
        local child = entry.node
        if entry.slot and pending[entry.name] ~= nil then
            child = assert(Structure.declared(pending[entry.name]), path .. "." .. entry.name .. " expects a declaration")
            pending[entry.name] = nil
        elseif child.kind == "layout" and not entry.key and next(pending) then
            child = copy(child)
            child.children = populate(child.children, pending, path)
        end
        result[i] = { name = entry.name, slot = entry.slot, key = entry.key, node = child }
    end
    return result
end

function Slots.fill(node, fields, path)
    assert(type(fields) == "table" and not getmetatable(fields), path .. ".slots expects a table")
    local pending = copy(fields)
    node.children = populate(node.children, pending, path .. ".slots")
    assert(not next(pending), path .. " unknown slot " .. tostring(next(pending)))
end

return Slots
