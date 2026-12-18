-- Drive composed controls through published regions, including capture,
-- selection, keyboard input and retirement of a disabled target.
local F=require("forma")
local fixture=require("tests.support.graphics.text")
local g=fixture.graphics()
local font=fixture.font(12)
g.getFont=function() return font end
local kit=F.controls {font=font}
local check=kit:checkbox {id="sound",label="Sound"}
local slider=kit:slider {id="volume",width=100,step=.1}
local field=kit:numberfield {id="level",value=2,min=0,max=9}
local picker=kit:colorpicker {id="rgb"}
local ui=F.new()
local root=ui:mount(F.column {check.body,slider.body,field.body,picker.body})
for i,w in ipairs({check,slider,field,picker}) do w:bind(root:child(i)) end
local input=kit:input(ui)
ui:draw()
assert(input:press(3,4) and input:release(3,4) and check.value)
input:press(10,34)
input:release(250,34)
assert(slider.value==1)
input:gamepad("dpleft")
assert(slider.value==.9)
input:key("tab")
input:key("a",true)
assert(input:textinput("4") and field.value==4)
assert(not input:textinput("x"))
ui:draw()
assert(input:semantics()[1].role=="checkbox")
input:press(2,2)
check.root:set("disabled",true)
assert(not input:release(2,2) and check.value)
