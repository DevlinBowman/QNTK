-- Check full-box hit testing and event ordering independent of any theme.
local F = require("forma")
local Button = F.button {}

local function overlap()
    local ui = F.new()
    local stack = F.plane { w = 180, h = 50 }
    local rect = { x = 0, y = 0, w = 180, h = 50 }
    stack:add(rect, Button { id = "under", width = 180, height = 50 })
    stack:add(rect, F.viewport { width = 90, height = 30, scroll_x = true,
        Button { id = "over", width = 180, height = 20 } })
    local mouse = F.pointer(ui)
    ui:mount(stack:build())
    ui:draw()
    mouse:refresh()
    assert(mouse:button(89, 19, true) == "over")
    assert(mouse:button(90, 19, true) == "under")
    ui:unmount()
end

return function()
    love = { graphics = require("tests.support.graphics.recorder")() }
    local ui = F.new()
    function love.graphics.intersectScissor() end
    overlap()
    local root = ui:mount(F.column { gap = 4,
        F.part("first", Button { id = "a", width = 180, height = 36, select_on_hover = true, F.row {} }),
        F.part("second", Button { id = "b", width = 180, height = 36 }),
    })
    local mouse = F.pointer(ui)
    ui:draw()
    assert(mouse:refresh() and not mouse:refresh())
    assert(mouse:button(179, 35) == "a")
    assert(not mouse:button(0, 0))
    assert(root:part("first"):property("hovered"))
    assert(not mouse:button(180, 35, true) and not mouse:button(0, 36, true))
    assert(not mouse:button(179, 40))
    assert(not root:part("first"):property("hovered"))
    assert(mouse:button(179, 75, true) == "b")
    local second = root:part("second")
    second:set("disabled", true)
    assert(not mouse:button(179, 75, true))
    ui:draw()
    assert(mouse:refresh() and #mouse.items == 1)
    second:set("disabled", false)
    ui:draw()
    assert(mouse:refresh() and mouse:button(179, 75, true) == "b")
    second:set("id", "c")
    assert(not mouse:button(179, 75, true))
    ui:draw()
    assert(mouse:refresh() and mouse:button(179, 75, true) == "c")
    ui:unmount()
    assert(not mouse:button(179, 75, true))
    print("whole-button regions, hover selection, gaps and stale targets passed")
end
