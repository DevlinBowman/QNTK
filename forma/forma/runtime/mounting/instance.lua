-- Expose mounted visits through stable public handles. Structural indexing
-- and exported part lookup share the same ordered population.
local Handles = require("forma.foundation.handles")
local Values = require("forma.runtime.properties.values")
local Inspection = require("forma.geometry.inspection")
local Layers = require("forma.runtime.rendering.layers")
local Records = require("forma.foundation.records")
local Context = require("forma.geometry.context")
local Publication = require("forma.geometry.publication")
local Membership = require("forma.runtime.mounting.membership")
local Bake = require("forma.runtime.rendering.bake")
local Instance = {}
local methods = {}
local wrap, resolve = Handles.family("Forma instance", methods)
local handles = setmetatable({}, { __mode = "kv" })

local function read(handle)
    local v = assert(resolve(handle), "expected a mounted visit")
    assert(not v.retired, v.path .. " is a retired visit")
    return v
end
Instance.read = read

function methods:alive()
    return not resolve(self).retired
end

function methods:behavior_names()
    local names = {}
    for name in pairs(read(self).node.behaviors or {}) do names[#names+1] = name end
    table.sort(names)
    return names
end

function methods:behavior(name)
    local v = read(self)
    if v.behaviors and v.behaviors[name]~=nil then return v.behaviors[name] end
    local entries = v.node.behaviors
    return entries and entries[name]
end

-- Replace only this visit's attachment. A stale caller cannot overwrite a
-- later assignment, and plans already bound to the old value keep running.
function methods:replace_behavior(name,expected,value)
    local v = read(self)
    if v.tree.busy or value==nil or expected==nil or not rawequal(self:behavior(name),expected) then
        return false
    end
    v.behaviors = v.behaviors or {}
    v.behaviors[name] = value
    return true
end

function methods:accepts_action(key)
    local v = resolve(self)
    if v.retired then return false end
    local check = v.node.accepts_action
    return not check or check(self, key)
end

function methods:contains(other)
    local ancestor,child=read(self),read(other)
    while child do
        if child==ancestor then return true end
        child=child.parent
    end
    return false
end

function methods:item(key)
    local v = read(self)
    local child = v.by_key and v.by_key[key]
    if child then return Instance.handle(child) end
end

function methods:reconcile(items)
    return Membership.reconcile(read(self), items)
end

function Instance.handle(v)
    local handle = handles[v]
    if not handle then
        handle = wrap(v)
        handles[v] = handle
    end
    return handle
end

function methods:part(name)
    local visit = read(self)
    local part = visit.parts[name]
    assert(part, visit.path .. ".parts." .. tostring(name) .. " is an unknown part")
    return Instance.handle(part)
end

function methods:child(index)
    local v = read(self)
    local children = v.published_children or v.children
    assert(children[index], v.path .. " missing child " .. tostring(index))
    return Instance.handle(children[index])
end

function methods:property(name)
    local cell = Values.cell(read(self), name)
    return cell.run and cell.run.to or cell.value
end

function methods:presented(name)
    return Values.presented(read(self), name)
end

function methods:cancel(name)
    return Values.stop(read(self), name, false)
end

function methods:settle(name)
    return Values.stop(read(self), name, true)
end

function methods:set(name, value)
    Values.set(read(self), name, value)
end

function methods:explain_surface()
    return Layers.report(read(self))
end

function methods:take_bake()
    return Bake.take(read(self))
end

function methods:invalidate_paint()
    Layers.refresh(read(self))
end

function methods:explain(name)
    return Values.explain(read(self), name)
end

function methods:measurement()
    local v = read(self)
    Publication.prepare(v.tree)
    return Context.snapshot(Records.report(v.geometry.plan), v.path)
end

function methods:bounds(space)
    return Inspection.bounds(read(self), space)
end

function methods:visible_bounds()
    return Inspection.visible(read(self))
end

function methods:explain_bounds()
    return Inspection.explain(read(self))
end

return Instance
