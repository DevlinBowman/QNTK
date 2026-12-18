-- Check allocation, copy-on-write, lease retirement, eviction and distinct
-- action owners against actual canvas calls, independent of logical stats.
local F = require("forma")
return function()
    local g = require("tests.support.graphics.canvas")()
    love = { graphics = g }
    local pool, paints = F.canvas_pool(400), 0
    local Tile = F.visual { properties = { shade = 0 }, draw = function(c)
        assert(c.shade >= 0)
        paints = paints + 1
    end }
    local face = F.shared(pool, Tile { width = 10, height = 10 })
    local Button = F.button {}
    local a,b = F.new(),F.new()
    local left = a:mount(Button { id="left", face })
    local right = b:mount(Button { id="right", face })
    a:draw()
    b:draw()
    assert(paints == 1 and pool:stats().borrows == 2 and g.created == 1)
    assert(a:hit(5,5,"action") == "left" and b:hit(5,5,"action") == "right")
    left:child(1):set("shade",1)
    a:draw()
    assert(g.created == 2 and paints == 2 and pool:stats().bytes == 800)
    a:unmount()
    assert(g.released == 1 and right:child(1):explain_surface().borrowers == 1)
    b:draw()
    assert(paints == 2)
    g.dpi = 2
    b:draw()
    assert(g.created == 3 and pool:stats().bytes == 1600)
    b:unmount()
    assert(g.created == g.released)
    local active = F.shared(pool, Button { id="inside", width=10,height=10 })
    a:mount(active)
    b:mount(active)
    a:draw()
    b:draw()
    assert(pool:stats().borrows == 0 and a:hit(5,5,"action") == "inside")
    a:unmount()
    b:unmount()
end
