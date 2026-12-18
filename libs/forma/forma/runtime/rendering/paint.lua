-- Draw in declaration order with one isolated LÖVE scope per visual. Local
-- offsets accumulate numerically so moving the host never changes layout.
local Geometry = require("forma.geometry.inspection")
local Bake = require("forma.runtime.rendering.bake")
local Scope = require("forma.runtime.rendering.graphics_scope")
local Regions = require("forma.runtime.interaction.regions")
local Resources = require("forma.runtime.mounting.resource_subscriptions")
local Paint = {}

local function context(v)
    v.region = Regions.recorder(v)
    if v.layer then v.paint_reads = {} end
    v.tree.stats.contexts = v.tree.stats.contexts + 1
    return setmetatable({}, {
        __index = function(_, name)
            if name == "width" or name == "height" then return v.geometry[name] end
            local cell = v.cells[name]
            if cell then
                if v.paint_reads and v.tree.collecting == v then v.paint_reads[name] = true end
                return cell.value
            end
            if name == "focused" or name == "pressed" then
                v.reads_input = true
                if name == "focused" then return v.tree.focus == v end
                return (v.claims or 0) > 0
            end
        end,
        __newindex = function() error("drawing context is read-only", 2) end,
        __metatable = "Forma draw context",
    })
end

local function visual(v, g, x, y)
    v.context = v.context or context(v)
    v.tree.stats.paints = v.tree.stats.paints + 1
    if v.paint_reads then
        for key in pairs(v.paint_reads) do v.paint_reads[key] = nil end
    end
    local previous = v.region_count or 0
    v.tree.collecting, v.region_count = v, 0
    local borrow = Resources.begin(v, "paint")
    Scope(g, x, y, v.node.draw, v.context, v.region, v.geometry.plan, borrow)
    Resources.finish(v)
    if previous ~= v.region_count then Regions.invalidate(v.tree) end
    v.tree.collecting = nil
end

local paint
local function scaled(child, g, sx, sy)
    g.scale(sx, sy)
    paint(child, g, 0, 0)
end

local function placed(child, g, x, y)
    local dx, dy, sx, sy = Geometry.offset(child, "paint")
    if sx == 0 or sy == 0 then return end
    if sx == 1 and sy == 1 then
        paint(child, g, x + dx, y + dy)
    else
        Scope(g, x + dx, y + dy, scaled, child, g, sx, sy)
    end
end

local function content(v, g, x, y)
    if v.split_surface then
        Bake.draw(v, g, x, y, visual)
    elseif v.node.draw then
        visual(v, g, x, y)
    end
    for i = 1, #v.children do
        placed(v.children[i], g, x, y)
    end
end

local function draw_visit(v, g, x, y)
    if v.node.material and not v.context then v.context = context(v) end
    if v.baked then return Bake.draw(v, g, x, y, content) end
    return content(v, g, x, y)
end

local function clipped(v, g)
    local box = v.geometry
    local pad = box.padding
    local x, y = g.transformPoint(pad, pad)
    local right, bottom = g.transformPoint(box.width - pad, box.height - pad)
    g.intersectScissor(x, y, math.max(0, right - x), math.max(0, bottom - y))
    draw_visit(v, g, 0, 0)
end

function paint(v, g, x, y)
    if v.geometry.clip then return Scope(g, x, y, clipped, v, g) end
    return draw_visit(v, g, x, y)
end

function Paint.draw(tree)
    local g = assert(love and love.graphics, "drawing requires love.graphics")
    if next(tree.layers) then
        local host = g.getCanvas()
        tree.scale = host and host:getDPIScale() or g.getDPIScale()
    end
    tree.busy = "paint"
    local ok, problem = pcall(placed, tree.root, g, 0, 0)
    tree.busy, tree.collecting, tree.presented = nil, nil, ok
    if not ok then
        Regions.invalidate(tree)
        error(problem, 0)
    end
end

return Paint
