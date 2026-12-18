-- Publish callable definitions and reusable declarations. Inspection returns
-- detached contract data, so callers never receive the shared composition records.
local Handles = require("forma.foundation.handles")
local Composition = require("forma.authoring.composition")
local Definition = {}
local Structure = require("forma.authoring.structure")
local methods = Structure.methods
Definition.part = Structure.part

local function apply(handle, fields)
    local node = Definition.read(handle)
    return Structure.declaration(Composition.apply(node, fields, node.kind, "declaration"))
end

local definition, defined = Handles.family("Forma definition", methods, apply)

function Definition.read(handle)
    return assert(defined(handle) or Structure.declared(handle), "expected a Forma definition or declaration")
end

local function designate(handle, field, value)
    local node = {}
    for key, value in pairs(Definition.read(handle)) do node[key] = value end
    node[field] = value
    if defined(handle) then return definition(node) end
    return Structure.declaration(node)
end

function Definition.action(handle, eligible)
    return designate(handle, "accepts_action", eligible)
end

-- Keep arbitrary behavior attachments passive. Only the coordinator
-- that owns a named behavior interprets it.
function Definition.attach(handle,name,behavior)
    assert(type(name)=="string" and name~="" and behavior~=nil,"expected a named behavior")
    local entries = {}
    for key,value in pairs(Definition.read(handle).behaviors or {}) do entries[key] = value end
    entries[name] = behavior
    return designate(handle,"behaviors",entries)
end

function Definition.bake(handle)
    return designate(handle, "baked", true)
end

function Definition.pixel_bake(handle)
    return designate(Definition.bake(handle),"nearest",true)
end

function Definition.shared(pool, handle)
    assert(Structure.declared(handle), "shared expects a declaration")
    local cache = require("forma.runtime.rendering.canvas_pool").read(pool)
    return designate(Definition.bake(handle), "pool", cache)
end

function Definition.live(handle)
    return designate(handle, "baked", false)
end

function Definition.with_resources(handle, manager)
    assert(manager and type(manager.borrow) == "function", "expected resource manager")
    return designate(handle, "resources", manager)
end

function Definition.root(handle)
    local node = assert(Structure.declared(handle), "mount expects a Forma declaration")
    Composition.check_parent(node, {}, "root")
    return node
end

function Definition.visual(fields)
    assert(type(fields) == "table" and type(fields.draw) == "function", "visual.draw expects a function")
    assert(fields.measure == nil or type(fields.measure) == "function", "visual.measure expects a function")
    return definition(Composition.create("visual", fields))
end

function Definition.layout(fields)
    assert(type(fields) == "table" and type(fields.measure) == "function", "layout.measure expects a function")
    assert(type(fields.arrange) == "function", "layout.arrange expects a function")
    assert(fields.draw == nil or type(fields.draw) == "function", "layout.draw expects a function")
    assert(fields.populate == nil or type(fields.populate) == "function", "layout.populate expects a function")
    return definition(Composition.create("layout", fields))
end

function Definition.component(fields)
    assert(type(fields) == "table", "component expects a table")
    local body = Structure.child(fields.body, "component.body")
    assert(not body.key, "keys require a layout")
    return definition(Composition.create("component", fields, body))
end

function Definition.replace(handle)
    return Composition.replacement(assert(defined(handle), "replace expects a definition"))
end

function methods:extend(fields)
    local base = Definition.read(self)
    return definition(Composition.apply(base, fields, base.kind, "specialization"))
end

local function describe(node)
    local result = { kind = node.kind, baked = node.baked, properties = {}, parts = {} }
    if node.behaviors then
        result.behaviors = {}
        for name in pairs(node.behaviors) do result.behaviors[name] = true end
    end
    result.material, result.resources = node.surface, node.resources
    result.keyed, result.projected = node.keyed, node.projected
    for name, rule in pairs(node.rules) do
        local field = { type = rule.type, default = rule.default, min = rule.min, max = rule.max }
        local input = node.inputs[name]
        if input then
            field.binding, field.value, field.source = input.binding, input.token or input.value, input.source
        end
        field.transition = node.transitions and node.transitions[name]
        result.properties[name] = field
    end
    result.children = {}
    for i, child in ipairs(node.children) do
        local item = describe(child.node)
        item.name, item.key, item.slot = child.name, child.key, child.slot
        result.children[i] = item
        if child.name then result.parts[child.name] = item end
        if not child.key and child.node.kind == "layout" then
            for name, entry in pairs(item.parts) do result.parts[name] = entry end
        end
    end
    return result
end

function methods:describe()
    return describe(Definition.read(self))
end

return Definition
