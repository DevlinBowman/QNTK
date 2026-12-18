-- Add a recording Canvas target to the headless graphics fixture. Keep
-- allocation, release and compositing observations independent of UI stats.
return function()
    local g = require("tests.support.graphics.recorder")()
    local push, pop = g.push, g.pop
    local stack, target, blend = {}, nil, "alphamultiply"
    g.draws, g.created, g.released, g.dpi = {}, 0, 0, 1
    function g.push(mode)
        stack[#stack + 1] = { target, blend }
        push(mode)
    end
    function g.pop()
        local state = table.remove(stack)
        target, blend = state[1], state[2]
        pop()
    end
    function g.newCanvas(w, h, options)
        local scale = options.dpiscale
        local canvas = {}
        function canvas:getPixelDimensions() return w * scale, h * scale end
        function canvas:getDPIScale() return scale end
        function canvas:release()
            assert(not self.released and self ~= target)
            self.released = true
            g.released = g.released + 1
        end
        g.created = g.created + 1
        return canvas
    end
    function g.setCanvas(canvas) target = canvas end
    function g.getCanvas() return target end
    function g.getDPIScale() return g.dpi end
    function g.setBlendMode(_, alpha) blend = alpha end
    function g.origin()
        local x, y = g.transformPoint(0, 0)
        g.translate(-x, -y)
    end
    function g.draw(canvas)
        assert(not canvas.released and canvas ~= target and blend == "premultiplied")
        local x, y = g.transformPoint(0, 0)
        g.draws[#g.draws + 1] = { x = x, y = y, canvas = canvas }
    end
    local function noop() end
    g.setScissor, g.setShader, g.setStencilTest, g.setColorMask, g.clear = noop, noop, noop, noop, noop
    return g
end
