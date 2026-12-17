-- Record the observable LÖVE operations used by the acceptance tests without
-- opening a window. Expected dimensions and positions live in the tests.
return function()
    local g = { calls = {} }
    local stack = {}
    local sx, sy = 1, 1
    local x, y, color = 0, 0, { 1, 1, 1, 1 }

    function g.push(mode)
        stack[#stack + 1] = { x, y, mode == "all" and color or nil, sx, sy }
    end

    function g.pop()
        local frame = assert(table.remove(stack), "graphics stack underflow")
        sx, sy = frame[4], frame[5]
        x, y, color = frame[1], frame[2], frame[3] or color
    end

    function g.getStackDepth() return #stack end
    function g.scale(ax, ay) sx, sy = sx * ax, sy * ay end
    function g.translate(dx, dy) x, y = x + dx * sx, y + dy * sy end
    function g.transformPoint(px, py) return px * sx + x, py * sy + y end
    function g.setColor(r, green, b, a) color = { r, green, b, a or 1 } end
    function g.getColor() return color[1], color[2], color[3], color[4] end

    function g.rectangle(mode, left, top, width, height)
        assert(mode == "fill")
        g.calls[#g.calls + 1] = {
            x = x + left * sx, y = y + top * sy, width = width * sx, height = height * sy, color = color,
        }
    end

    return g
end
