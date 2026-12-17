-- Derive detached bounds and explanations from the published arrangement.
-- Root projection follows parent placements and never samples host graphics.
local Publication = require("forma.geometry.publication")
local Inspection = {}

local function placement(v)
    if v.parent and v.parent.geometry.positions then
        local pos = v.parent.geometry.positions[v.index]
        return pos.x, pos.y, pos.sx, pos.sy
    end
    return 0, 0, 1, 1
end

-- A local translation follows the parent layout scale. Hit testing can
-- explicitly retain the resting box or opt this entire visit out.
function Inspection.offset(v, mode)
    local x, y, sx, sy = placement(v)
    if mode and v.holds and v.holds > 0 then return x, y, 0, 0 end
    if not mode or not v.node.projected then return x, y, sx, sy end
    local cells = v.cells
    local scale = cells.scale.value
    if mode == "hit" then
        if cells.hit.value == "none" or scale == 0 then return x, y, 0, 0 end
        if cells.hit.value == "layout" then return x, y, sx, sy end
    end
    return x + sx * cells.offset_x.value, y + sy * cells.offset_y.value, sx * scale, sy * scale
end

function Inspection.bounds(v, space)
    assert(space == nil or space == "parent" or space == "root" or space == "presented", "unknown coordinate space")
    Publication.prepare(v.tree)
    local mode = space == "presented" and "paint" or nil
    local x, y, sx, sy = Inspection.offset(v, mode)
    if space == "root" or mode then
        local parent = v.parent
        while parent do
            local dx, dy, ax, ay = Inspection.offset(parent, mode)
            x, y = x * ax + dx, y * ay + dy
            sx, sy = sx * ax, sy * ay
            parent = parent.parent
        end
    end
    return { x = x, y = y, width = v.geometry.width * sx, height = v.geometry.height * sy }
end

-- Intersect the submitted rectangle with each local clip before projecting
-- to its parent. Empty results cannot satisfy a visible-frame wait.
function Inspection.visible(v)
    Publication.prepare(v.tree)
    local left, top, right, bottom = 0, 0, v.geometry.width, v.geometry.height
    while v do
        local g = v.geometry
        if g.clip then
            left, top = math.max(left, g.padding), math.max(top, g.padding)
            right, bottom = math.min(right, g.width - g.padding), math.min(bottom, g.height - g.padding)
        end
        local x, y, sx, sy = Inspection.offset(v, "paint")
        if sx == 0 or sy == 0 or right <= left or bottom <= top then return end
        left, right = x + left * sx, x + right * sx
        top, bottom = y + top * sy, y + bottom * sy
        v = v.parent
    end
    return { x = left, y = top, width = right - left, height = bottom - top }
end

function Inspection.work(v)
    Publication.prepare(v.tree)
    return { path = v.path, measures = v.measures, arrangements = v.arrangements }
end

function Inspection.explain(v)
    local bounds = Inspection.bounds(v)
    local g = v.geometry
    local info = {
        bounds = bounds, overflow = g.overflow, ordinal = v.index, path = v.path,
        desired = { width = g.wanted_w, height = g.wanted_h },
        work = Inspection.work(v),
    }
    info.key, info.presented = v.key, Inspection.bounds(v, "presented")
    if v.node.projected then info.hit = v.cells.hit.value end
    local owner = v.parent or v
    local layout = owner.geometry
    info.owner, info.cause = owner.path, layout.cause
    info.inputs, info.children = {}, {}
    for key, value in pairs(layout.measure_reads or {}) do info.inputs[key] = value end
    for key, value in pairs(layout.arrange_reads or {}) do info.inputs[key] = value end
    if layout.positions then
        if v.parent then info.outside = layout.positions[v.index].overflow end
        for i, child in ipairs(owner.children) do
            info.children[i] = { width = child.geometry.width, height = child.geometry.height }
        end
    end
    return info
end

return Inspection
