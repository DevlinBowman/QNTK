-- Own one reusable pixel result per opted-in visit. Writes follow the
-- enclosing bake boundaries without scanning unrelated siblings.
local Cache = require("forma.runtime.rendering.canvas_pool")
local Layers = {}

local function record(v, phase, cause)
    local history = v.tree.history
    if history then history:record(v, phase, cause) end
end

-- An explicitly live descendant makes every enclosing capture time-dependent.
local function live(layer, delta)
    while layer do
        layer.live = layer.live + delta
        layer = layer.parent
    end
end

-- A material requests one bounded composite, even around live siblings.
-- Absorb the immediate static body to avoid capturing its pixels twice.
function Layers.attach(v, inherited, parent, absorbed)
    local requested = v.node.baked
    if requested == nil then requested = inherited end
    v.enclosing = parent
    if v.node.baked == false then live(parent, 1) end
    v.baked = v.node.material ~= nil or requested and not v.has_live and not absorbed
    v.split_surface = not v.baked and requested and v.has_live and v.node.draw ~= nil
    if v.baked or v.split_surface then
        v.tree.on_geometry = Layers.geometry
        v.layer = { parent = parent, dirty = true, live = 0, captures = 0, draws = 0 }
        local layers = v.tree.layers
        layers[v.layer] = true
    else
        v.layer = parent
    end
    v.inherit_bake = requested and v.has_live and not v.baked
    local enclosing = v.layer
    if v.split_surface then enclosing = parent end
    v.child_layer = enclosing
    for _, child in ipairs(v.children) do
        local shared = v.node.material and #v.children == 1 and not child.has_live and not v.node.draw
        Layers.attach(child, v.inherit_bake, enclosing, shared)
    end
end

function Layers.geometry(v)
    record(v, "layout", v.geometry.cause)
    local layer = v.layer
    while layer do
        layer.cause = v.geometry.cause
        layer.fits = nil
        layer.dirty = true
        layer = layer.parent
    end
end

local function invalidate(layer, cause)
    while layer do
        layer.cause = cause
        layer.dirty = true
        layer = layer.parent
    end
end

function Layers.invalidate(v, cause)
    cause = cause or v.path .. " paint"
    record(v, "paint", cause)
    invalidate(v.layer, cause)
end

function Layers.outer(v, cause)
    cause = cause or v.path .. " projection"
    record(v, "projection", cause)
    invalidate(v.enclosing, cause)
end

local function descendants(v)
    if v.baked or v.split_surface then v.layer.dirty, v.layer.private = true, true end
    for _, child in ipairs(v.children) do descendants(child) end
end

function Layers.refresh(v)
    assert(not v.tree.busy, "cannot invalidate paint during evaluation")
    v.tree.presented = false
    local layer = v.layer
    while layer do layer.private = true layer = layer.parent end
    Layers.invalidate(v, v.path .. " explicit refresh")
    descendants(v)
end

function Layers.discard(layer, stats)
    if layer.canvas then
        if layer.loan then Cache.drop(layer) else layer.canvas:release() end
        layer.canvas, layer.surface = nil, nil
        stats.canvases = stats.canvases - 1
        stats.pixels = stats.pixels - layer.pixels
    end
    layer.dirty = true
end

function Layers.report(v)
    local l = v.layer
    if not l then return end
    return {
        path = v.path, owns = v.baked or v.split_surface or false,
        material = v.node.surface, live = l.live, dirty = l.dirty,
        cached = l.canvas ~= nil, pixels = l.canvas and l.pixels or 0,
        width = l.width, height = l.height, dpi = l.scale, padding = l.padding,
        borrowers = l.loan and l.loan.refs, cause = l.cause,
        captures = l.captures, composites = l.draws,
    }
end

function Layers.detach(v)
    if v.node.baked == false then live(v.enclosing, -1) end
    if not v.baked and not v.split_surface then return end
    Layers.discard(v.layer, v.tree.stats)
    v.tree.layers[v.layer] = nil
end

function Layers.release(tree)
    assert(not tree.busy, "cannot release bakes during evaluation")
    for layer in pairs(tree.layers) do Layers.discard(layer, tree.stats) end
end

return Layers
