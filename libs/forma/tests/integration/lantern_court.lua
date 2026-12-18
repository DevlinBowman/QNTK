-- Verify the example routes pointer, keyboard and palette edits without
-- touching the desktop. A blinking actor never invalidates the floor.
local F=require("forma")
local g=require("tests.support.graphics.text").graphics()
local newCanvas=g.newCanvas
function g.newCanvas(...)
    local canvas=newCanvas(...)
    function canvas:setFilter(a,b) assert(a=="nearest" and b=="nearest") end
    return canvas
end
local scene=require("examples.forma.lantern_court.scene").new(F,480,240)
scene:draw()
assert(#scene.pointer.items==30)
scene:point(240,120,true)
scene:update(2.4)
scene:draw()
local key=scene.root:part("courier"):property("spot")
assert(key~="3:3" and scene.root:part("coat"):property("frame")==2)
scene:key("left")
scene:key("return")
scene:draw()
assert(scene.root:part("courier"):property("spot")~=key)
assert(scene.ui:stats().bakes==1)
scene:key("p")
scene:draw()
assert(scene.ui:stats().bakes==2)
scene.ui:unmount()
