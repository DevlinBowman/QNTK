-- Drive disclosure, page switching, modal isolation and resizing through
-- mounted content and assert retained geometry at each boundary.
local F=require("forma")
local fixture=require("tests.support.graphics.text")
fixture.graphics()
local kit=F.controls {font=fixture.font(12)}
local ui=F.new()
local label=F.row {width=100,height=20}
local items={{id="a",label="A",content=label},{id="b",label="B",content=label}}
for _,kind in ipairs({"tabs","accordion"}) do
    local w=kit[kind](kit,{id="menu",items=items})
    w:bind(ui:mount(w.body))
    w:choose("b")
    ui:draw()
    assert(w.value=="b" and w.root:child(kind=="tabs" and 2 or 4):item("b"))
end
local base=kit:button {id="base",width=160,label="Base"}
local inner=kit:button {id="inner",label="Inside"}
local modal=kit:modal {width=160,height=100,base=base.body,content=inner.body,
    bind=function(root) inner:bind(root) end}
modal:bind(ui:mount(modal.body))
base:bind(modal.root:child(1))
local input=kit:input(ui)
ui:draw()
assert(input:key("tab")=="base")
modal:show(input)
ui:draw()
assert(not input:press(2,2))
assert(input:key("tab")=="inner")
input:key("escape")
ui:draw()
assert(not modal.visible and input.nav:activate()=="base")
local split=kit:splitpane {id="pane",width=200,first=F.row{},second=F.row{}}
split:bind(ui:mount(split.body))
ui:draw()
assert(input:press(105,10))
input:release(125,10)
assert(split.root:child(1):bounds().width==120)
local window=kit:window {id="size",width=200,height=100,content=label}
window:bind(ui:mount(window.body))
ui:draw()
assert(input:press(195,95))
input:release(215,105)
assert(window.root:bounds().width==220 and window.root:bounds().height==110)
