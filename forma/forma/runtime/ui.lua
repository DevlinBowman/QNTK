-- A UI owns one mounted root. Reads and drawing share a preparation barrier
-- so that callers need no layout or invalidation bookkeeping.
local Handles = require("forma.foundation.handles")
local Definition = require("forma.authoring.definition")
local Publication = require("forma.geometry.publication")
local Tree = require("forma.runtime.mounting.tree")
local Motion = require("forma.runtime.presentation.motion")
local Values = require("forma.runtime.properties.values")
local Instance = require("forma.runtime.mounting.instance")
local Paint = require("forma.runtime.rendering.paint")
local Layers = require("forma.runtime.rendering.layers")
local Regions = require("forma.runtime.interaction.regions")
local Ownership = require("forma.runtime.interaction.ownership")
local Lease = require("forma.runtime.presentation.lease")
local methods = {}
local wrap, read = Handles.family("Forma UI", methods)
local UI = {}
local Scopes = require("forma.runtime.properties.package_scope")

function UI.new(options)
    options = options or {}
    assert(not options.name or type(options.name) == "string", "expected a UI name")
    return wrap({ resources = options.resources, scope = Scopes.read(options.scope), name = options.name })
end

function methods:mount(declaration)
    local state = read(self)
    assert(not state.tree or not state.tree.busy, "cannot mount during evaluation")
    local tree = Tree.mount(Definition.root(declaration), state.resources, state.scope)
    tree.name = state.name
    if state.tree then Tree.retire(state.tree.root) end
    state.tree = tree
    return Instance.handle(tree.root)
end

function methods:unmount()
    local state = read(self)
    if not state.tree then return false end
    assert(not state.tree.busy, "cannot unmount during evaluation")
    Tree.retire(state.tree.root)
    state.tree = nil
    return true
end

function methods:focus(handle)
    Ownership.focus(read(self).tree, handle and Instance.read(handle))
end

function methods:focused()
    local tree = read(self).tree
    if tree and tree.focus then return Instance.handle(tree.focus) end
end

function methods:capture(stream, handle)
    return Ownership.capture(read(self).tree, stream, Instance.read(handle))
end

function methods:lease(spec)
    return Lease.new(assert(read(self).tree, "mount before reserving"), spec, Instance.read)
end

function methods:advance(dt)
    local tree = assert(read(self).tree, "mount before advancing")
    return Motion.advance(tree, dt, Values.publish)
end

function methods:draw()
    local tree = assert(read(self).tree, "mount a declaration before drawing")
    assert(not tree.busy, "cannot draw during evaluation")
    Publication.prepare(tree)
    Paint.draw(tree)
end

function methods:hit(x, y, channel)
    local tree = assert(read(self).tree, "mount a declaration before picking")
    local key, owner, bounds = Regions.hit(tree, x, y, channel)
    if key then return key, Instance.handle(owner), bounds end
end

function methods:regions(channel)
    return Regions.snapshot(read(self).tree, channel or "hover", Instance.handle)
end

function methods:release_bakes()
    local tree = read(self).tree
    if tree then Layers.release(tree) end
end

function methods:region_revision()
    local tree = assert(read(self).tree, "mount before inspecting regions")
    tree.region_stamp = tree.region_stamp or {}
    return tree.region_stamp, tree.stats.solves
end

function methods:layout_revision()
    return assert(read(self).tree, "mount before inspecting layout").stats.solves
end

function methods:trace(limit)
    local tree = assert(read(self).tree, "mount before tracing")
    require("forma.runtime.diagnostics").trace(tree, limit)
end

function methods:inspect(x, y)
    return require("forma.runtime.diagnostics").inspect(read(self).tree, x, y)
end

function methods:stats()
    local tree = assert(read(self).tree, "mount a declaration before inspecting work")
    local result = {}
    for k, value in pairs(tree.stats) do result[k] = value end
    return result
end

return UI
