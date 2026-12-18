-- Rasterize settled local content on demand. A hit draws one LÖVE Canvas
-- at the current position without entering the subtree or measuring it.
local Layers = require("forma.runtime.rendering.layers")
local Scope = require("forma.runtime.rendering.graphics_scope")
local Resources = require("forma.runtime.mounting.resource_subscriptions")
local Cache = require("forma.runtime.rendering.canvas_pool")
local Pixels = require("forma.geometry.pixels")
local Bake = {}

local function fits(v)
    local g = v.geometry
    if v.node.draw and (g.wanted_w > g.width or g.wanted_h > g.height) then return false end
    for i, child in ipairs(v.children) do
        local pos = g.positions and g.positions[i]
        if pos and pos.overflow then return false end
        if not pos and (child.geometry.width > g.width or child.geometry.height > g.height) then return false end
        -- A nested clip constrains the entire branch to this child box.
        -- Its own bake must still validate its unscissored capture.
        if not child.geometry.clip and not fits(child) then return false end
    end
    return true
end

local function target(v, g, scale)
    local layer, stats = v.layer, v.tree.stats
    local w, h = math.ceil(v.geometry.width), math.ceil(v.geometry.height)
    local pad = v.node.material and v.node.material.padding or 0
    w, h = w + pad * 2, h + pad * 2
    if layer.width ~= w or layer.height ~= h or layer.scale ~= scale then
        Layers.discard(layer, stats)
    end
    if not layer.canvas then
        layer.canvas = g.newCanvas(w, h, { dpiscale = scale })
        if v.node.nearest then layer.canvas:setFilter("nearest","nearest") end
        layer.width, layer.height, layer.scale = w, h, scale
        local pw, ph = layer.canvas:getPixelDimensions()
        layer.pixels = pw * ph
        layer.padding = pad
        layer.surface = { canvas = layer.canvas, size = { pw, ph }, dpi = scale, padding = pad }
        stats.canvases = stats.canvases + 1
        stats.pixels = stats.pixels + layer.pixels
        stats.peak_pixels = math.max(stats.peak_pixels, stats.pixels)
    end
end

local function begin_capture(g, canvas)
    g.setCanvas(canvas)
    g.origin()
    g.setScissor()
    g.setShader()
    g.setStencilTest()
    g.setColorMask(true, true, true, true)
    g.setBlendMode("alpha", "alphamultiply")
    g.setColor(1, 1, 1, 1)
    g.clear(0, 0, 0, 0)
end

local function capture(v, g, content)
    begin_capture(g, v.layer.canvas)
    if v.layer.padding > 0 then g.translate(v.layer.padding, v.layer.padding) end
    content(v, g, 0, 0)
end

-- LÖVE 11 can restore the scissor before switching back from a canvas.
-- Reapply the logical rectangle with the destination's Y axis and DPI.
local function try_capture(g, callback, ...)
    local ok, problem = pcall(Scope, g, 0, 0, callback, ...)
    if g.getScissor then
        local x, y, w, h = g.getScissor()
        if x then g.setScissor(x, y, w, h) end
    end
    return ok, problem
end

local function replay(v, g, freeze)
    local layer, material = v.layer, v.node.material
    assert(g.getCanvas() ~= layer.canvas, "cannot sample the active render target")
    g.setBlendMode("alpha", "premultiplied")
    g.setColor(1, 1, 1, 1)
    local stats = v.tree.stats
    stats.composites = stats.composites + 1
    layer.draws = layer.draws + 1
    if not material then
        if v.node.nearest then
            local x,y=Pixels.origin(0,0,g)
            return g.draw(layer.canvas,x,y)
        end
        return g.draw(layer.canvas)
    end
    local surface = layer.surface
    surface.width, surface.height = v.geometry.width, v.geometry.height
    if not freeze then surface.x, surface.y = g.transformPoint(layer.padding, layer.padding) end
    stats.passes = stats.passes + 1
    material.draw(v.context, surface, Resources.begin(v, "replay"))
    Resources.finish(v)
end

-- A filtered source still lacks its final shader pass. Freeze it once at
-- departure so the host can release all contributing visits and resources.
local function freeze(v, g, canvas)
    begin_capture(g, canvas)
    replay(v, g, true)
end

local function snapshot(v)
    local g, layer, stats = love.graphics, v.layer, v.tree.stats
    local canvas = g.newCanvas(layer.width, layer.height, { dpiscale = layer.scale })
    v.tree.busy = "paint"
    local ok, problem = try_capture(g, freeze, v, g, canvas)
    v.tree.busy = nil
    if not ok then
        canvas:release()
        error(problem, 0)
    end
    stats.snapshots = stats.snapshots + 1
    stats.peak_pixels = math.max(stats.peak_pixels, stats.pixels + layer.pixels)
    return canvas, v.geometry.width, v.geometry.height, layer.padding
end

-- Unfiltered surfaces can move to the host without a copy.
function Bake.take(v)
    local layer, stats = v.layer, v.tree.stats
    assert(not v.tree.busy and v.tree.presented and v.baked and layer.canvas and not layer.dirty,
        "expected a presented isolated bake")
    if layer.loan or v.node.material then return snapshot(v) end
    local canvas = layer.canvas
    layer.canvas, layer.dirty, layer.surface = nil, true, nil
    stats.canvases, stats.pixels = stats.canvases - 1, stats.pixels - layer.pixels
    return canvas, layer.width, layer.height
end

function Bake.draw(v, g, x, y, content)
    local layer, stats = v.layer, v.tree.stats
    local scale = v.tree.scale
    if layer.dirty or scale ~= layer.scale or layer.live > 0 then
        if layer.fits == nil then
            layer.fits = v.geometry.width > 0 and v.geometry.height > 0 and (v.node.material ~= nil or fits(v))
            if not layer.fits then Layers.discard(layer, stats) end
        end
        if not layer.fits then return content(v, g, x, y) end
        if layer.loan then Layers.discard(layer, stats) end
        if not layer.canvas and Cache.borrow(v, scale) then
            return Scope(g, x, y, replay, v, g)
        end
        target(v, g, scale)
        layer.dirty = true
        local ok, problem = try_capture(g, capture, v, g, content)
        if not ok then error(problem, 0) end
        layer.dirty = false
        layer.captures = layer.captures + 1
        stats.bakes = stats.bakes + 1
        Cache.publish(v)
    else
        stats.reuses = stats.reuses + 1
    end
    Scope(g, x - layer.padding, y - layer.padding, replay, v, g)
end

return Bake
