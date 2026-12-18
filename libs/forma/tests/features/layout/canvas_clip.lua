-- Model LÖVE restoring a logical scissor while the outgoing canvas is still
-- bound. A partially visible card must composite with the window's clip.
local F = require("forma")

local function window()
    local g = require("tests.support.graphics.canvas")()
    local push, pop, draw = g.push, g.pop, g.draw
    local stack, clip, applied = {}, nil, nil
    function g.push(mode)
        stack[#stack + 1] = { clip = clip }
        push(mode)
    end
    function g.pop()
        local outgoing, previous = g.getCanvas(), clip
        clip = table.remove(stack).clip
        pop()
        if outgoing ~= g.getCanvas() then applied = nil
        elseif previous ~= clip then applied = clip end
    end
    function g.setScissor(x, y, w, h)
        clip = x and { x, y, w, h }
        applied = clip
    end
    function g.getScissor()
        if clip then return clip[1], clip[2], clip[3], clip[4] end
    end
    g.intersectScissor = g.setScissor
    function g.draw(canvas)
        assert(not g.getCanvas() and applied and applied[1] == 5 and applied[2] == 31
            and applied[3] == 40 and applied[4] == 24, "window clip lost during card repaint")
        draw(canvas)
    end
    return g
end

return function()
    local g = window()
    love.graphics = g
    g.translate(5, 31)
    local card = F.bake(F.visual { width = 40, height = 50, draw = function() end })
    local ui = F.new()
    local root = ui:mount(F.viewport { width = 40, height = 24, scroll_y = true, y = -12, card {} })
    ui:draw()
    ui:draw()
    root:child(1):invalidate_paint()
    ui:draw()
    assert(#g.draws == 3 and ui:stats().bakes == 2 and not g.getScissor())
    ui:unmount()
end
