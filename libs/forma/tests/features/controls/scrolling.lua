-- Simulate nested wheel movement, overshoot handoff, thumb capture,
-- touch momentum and an explicit reveal of a clipped descendant.
local F=require("forma")
local fixture=require("tests.support.graphics.text")
fixture.graphics()
local ui,kit=F.new(),F.controls {font=fixture.font(12)}
local row=F.row {height=60,width=40}
local inner=kit:scroll {id="inner",width=80,height=60,momentum=true,content=F.column {row,row}}
local outer=kit:scroll {id="outer",width=110,height=80,content=F.column {inner.body,row,row}}
outer:bind(ui:mount(outer.body))
inner:bind(outer.root:child(1):child(1))
local input=kit:input(ui)
ui:draw()
assert(input:wheel(4,5,-2)==0)
assert(inner.root:property("offset")==60 and outer.root:property("offset")==20)
outer.controller:key("home")
ui:draw()
assert(input:press(76,35))
input:release(76,5)
assert(inner.root:property("offset")==0)
ui:draw()
input:touchpressed(1,10,45)
input:touchmoved(1,10,25,.1)
input:touchreleased(1,10,25)
inner.controller:advance(.1)
assert(inner.root:property("offset")>20)
inner.controller:reveal_visit(inner.root:child(1):child(2))
assert(inner.root:property("offset")==60)
local button=kit:button {id="choice",label="Choice",height=30}
local list=kit:scroll {id="menu",width=100,height=60,content=F.column {button.body,row,row}}
list:bind(ui:mount(list.body))
button:bind(list.root:child(1):child(1))
ui:draw()
assert(input:key("tab")=="choice")
assert(input:key("pagedown") and list.root:property("offset")==60)
ui:draw()
assert(input:key("pageup") and list.root:property("offset")==0)
