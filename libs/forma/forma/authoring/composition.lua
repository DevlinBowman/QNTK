-- Resolve public overrides into persistent component descriptions. Parent
-- bindings and explicit part inputs survive a replacement's new defaults.
local Handles = require("forma.foundation.handles")
local Properties = require("forma.authoring.properties")
local Surface = require("forma.authoring.surface")
local Structure = require("forma.authoring.structure")
local replacement, replacement_node = Handles.family("Forma replacement")
local Timing = require("forma.authoring.timing")
local Composition = { replacement = replacement }

local function copy(input)
    local out = {}
    for key, value in pairs(input) do out[key] = value end
    return out
end

local function set_input(node, key, value, path, source)
    local name = path .. "." .. tostring(key)
    node.inputs[key] = Properties.input(node.rules[key], value, name, source)
end

local function check_inputs(node, parent, path)
    for name, input in pairs(node.inputs) do
        if input.binding then
            Properties.check_binding(parent[input.binding], node.rules[name],
                path .. "." .. name, input.binding)
        end
    end
end

function Composition.check_parent(node, parent, path)
    check_inputs(node, parent, path)
    if node.kind == "layout" then
        Structure.walk(node, path, function(child, place)
            check_inputs(child.node, parent, place)
        end)
    end
end

local function validate(node, path)
    Timing.check(node, path)
    Structure.check_names(node, path)
    if node.kind == "component" then
        Structure.walk(node, path, function(child, place)
            check_inputs(child.node, node.rules, place)
        end)
    end
    return node
end

local function replace(old, new, path)
    local result = copy(new)
    result.resources = old.resources or new.resources
    if old.behaviors then
        result.behaviors = copy(new.behaviors or {})
        for name,value in pairs(old.behaviors) do result.behaviors[name] = value end
    end
    result.inputs = copy(new.inputs)
    if old.kind == "layout" then
        assert(new.kind == "layout", path .. " replacement must arrange the retained children")
        assert(not new.populate or (#old.children == 0 and not old.keyed), path .. " replacement supplies its own children")
        assert(not old.projected or new.projected, path .. " replacement must support projection")
        result.children, result.keyed = old.children, old.keyed
        if old.surface then Surface.assign(result, old.surface) end
    end
    for name, input in pairs(old.inputs) do
        if input.binding or input.source == "declaration" or input.source == "patch" then
            local rule = result.rules[name]
            local field = path .. "." .. name
            assert(rule, field .. " missing from replacement")
            if input.reference then
                Properties.check_binding(input.reference.rule, rule, field, input.reference.path)
            elseif not input.binding then
                Properties.validate(rule, input.value, field)
            end
            result.inputs[name] = input
        end
    end
    result.transitions = Timing.merge(new.transitions, old.transitions, path)
    Timing.check(result, path)
    return result
end

local function patched_children(children, pending, path)
    local result = {}
    for i, child in ipairs(children) do
        local current, name = child.node, child.name
        if name and pending[name] ~= nil then
            local edit, place = pending[name], path .. ".parts." .. name
            pending[name] = nil
            local new = replacement_node(edit)
            current = new and replace(current, new, place)
                or Composition.apply(current, edit, place, "patch")
        end
        if not child.key and current.kind == "layout" and next(pending) then
            current = copy(current)
            current.children = patched_children(current.children, pending, path)
        end
        result[i] = { name = name, slot = child.slot, node = current, key = child.key }
    end
    return result
end

local function patch_parts(node, parts, path)
    assert(type(parts) == "table" and not getmetatable(parts), path .. ".parts expects a table")
    local pending = copy(parts)
    node.children = patched_children(node.children, pending, path)
    local missing = next(pending)
    assert(missing == nil, path .. ".parts." .. tostring(missing) .. " is an unknown part")
end

function Composition.apply(base, fields, path, source)
    assert(type(fields) == "table" and not getmetatable(fields), path .. " expects a property table")
    local node = copy(base)
    node.inputs = copy(base.inputs)
    if base.kind == "layout" then
        fields, node.children, node.keyed = Structure.layout(base, fields, path)
    end
    for name, value in pairs(fields) do
        if name == "material" and node.projected and not node.rules.material then
            Surface.assign(node, value)
        elseif name ~= "parts" and name ~= "transitions" and (name ~= "slots" or node.rules.slots) then
            set_input(node, name, value, path, source)
        end
    end
    node.transitions = Timing.merge(base.transitions, fields.transitions, path)
    if fields.slots ~= nil and not node.rules.slots then require("forma.authoring.slots").fill(node, fields.slots, path) end
    if fields.parts ~= nil then patch_parts(node, fields.parts, path) end
    return validate(node, path)
end

function Composition.create(kind, fields, part)
    local projected = kind == "layout" and fields.projected
    assert(projected == nil or type(projected) == "boolean", "projected expects a boolean")
    local rules = Properties.schema(fields.properties, kind, projected)
    local node = { kind = kind, rules = rules, inputs = {}, children = part and { part } or {} }
    node.transitions = Timing.merge(nil, fields.transitions, kind)
    local callbacks = { properties = true, transitions = true }
    if kind == "layout" then
        node.projected, callbacks.projected = projected, true
        if projected and fields.material and not rules.material then
            Surface.assign(node, fields.material)
            callbacks.material = true
        end
        node.measure, node.arrange = fields.measure, fields.arrange
        node.draw, node.populate = fields.draw, fields.populate
        callbacks.draw, callbacks.populate = true, true
        callbacks.measure, callbacks.arrange = true, true
    elseif kind == "visual" then
        node.draw, callbacks.draw = fields.draw, true
        node.measure, callbacks.measure = fields.measure, true
    else
        callbacks.body = true
    end
    for name, value in pairs(fields) do
        if not callbacks[name] then set_input(node, name, value, kind, "definition") end
    end
    return validate(node, kind)
end

return Composition
