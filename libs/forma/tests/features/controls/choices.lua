-- Use the actual kit router to select and filter rows and verify that
-- unchanged keyed rows keep their mounted identities.
local F=require("forma")
local fixture=require("tests.support.graphics.text")
local g=fixture.graphics()
g.getFont=function() return fixture.font(12) end
local kit=F.controls {font=fixture.font(12)}
local ui=F.new()
local items={{id="a",label="Alpha"},{id="b",label="Beta"}}
local function mount(control)
    control:bind(ui:mount(control.body))
    ui:draw()
    return kit:input(ui)
end
local drop=kit:dropdown {id="d",label="Pick",items=items}
local input=mount(drop)
input:key("tab")
input:key("return")
ui:draw()
input:key("tab")
input:key("return")
assert(drop.value=="a" and not drop.open)
local combo=kit:combobox {id="q",items=items}
input=mount(combo)
input:key("tab")
input:textinput("bet")
ui:draw()
assert(not combo.list:item("a") and combo.list:item("b"))
input:key("return")
assert(combo.value=="b" and not combo.open)
local multi=kit:multiselect {id="m",items=items}
mount(multi)
local row=multi.list:item("b")
multi:choose("b")
multi:choose("a")
assert(multi.value.a and multi.value.b and row==multi.list:item("b"))
local tree=kit:tree {id="t",items={{id="root",label="Root",children=items}}}
mount(tree)
tree:choose("root")
assert(tree.list:item("a"))
tree:choose("root")
assert(not tree.list:item("a"))
for _,kind in ipairs({"radiogroup","listbox","segmented"}) do
    local w=kit[kind](kit,{id="s",items=items})
    mount(w)
    w:choose("b")
    assert(w.list:item("b"):property("selected") and not w.list:item("a"):property("selected"))
end
