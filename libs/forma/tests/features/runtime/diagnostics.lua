-- Diagnostics follow the actual dependency graph, survive detached report
-- edits, and discard old events when the caller's history fills.
local F = require("forma")
return function()
    love = { graphics = require("tests.support.graphics.canvas")() }
    local ui = F.new { name = "probe" }
    local root = ui:mount(F.bake(F.meter { value = 0.25 }))
    ui:draw()
    ui:trace(2)
    for _,value in ipairs { 0.2, 0.7, 0.4 } do root:set("value",value) ui:draw() end
    local frame = ui:inspect(1,1)
    assert(#frame.history == 2 and frame.history[1].cause == "root.value")
    assert(#frame.nodes > 0 and frame.nodes[1].paint_cause == "root.value")
    assert(frame.nodes[1].values.value==.4)
    frame.nodes[1].values.value = 0
    assert(root:presented("value")==.4)
    frame.history[1].cause = "modified"
    assert(ui:inspect().history[1].cause == "root.value" and #ui:inspect(-1,-1).nodes == 0)
    ui:trace(0)
    assert(#ui:inspect().history == 0)
    ui:unmount()
end
