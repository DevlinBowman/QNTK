-- Reorder mid-flight, cross between roots, and settle reduced motion.
-- A moving surface keeps its own hit geometry and retained pixels.
local F = require("forma")
return function()
    love = { graphics = require("tests.support.graphics.canvas")() }
    local slide = F.transition { duration = 1 }
    local body = F.bake(F.button {} { width=20, height=10, id="card" })
    local item = F.layer { body=body, transitions={offset_x=slide,offset_y=slide} }
    local ui = F.new()
    local row = ui:mount(F.row { F.key("a",item), F.key("b",item) })
    ui:draw()
    local nodes = { a=row:item("a"), b=row:item("b") }
    local before = F.reflow.capture(nodes)
    row:reconcile { "b", "a" }
    F.reflow.apply(before,nodes)
    ui:advance(0.25)
    ui:draw()
    assert(nodes.a:bounds("presented").x == 5 and ui:stats().bakes == 2)
    before = F.reflow.capture(nodes)
    row:reconcile { "a", "b" }
    F.reflow.apply(before,nodes)
    assert(nodes.a:bounds("presented").x == 5)
    ui:advance(0.5)
    assert(nodes.a:bounds("presented").x == 2.5)
    local other = F.new()
    local target = other:mount(F.column { item,item }):child(2)
    F.reflow.apply(F.reflow.capture(nodes),{a=target})
    assert(target:bounds("presented").y == 0 and target:bounds("presented").x == 2.5)
    F.reflow.apply({}, {a=target}, { reduced=true })
    assert(target:bounds("presented").y == 10 and other:stats().active == 0)
    other:unmount()
    ui:unmount()
end
