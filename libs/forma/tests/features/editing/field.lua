-- Test selection, history, composition and clipboard against synthetic
-- values. Use a deterministic font to verify scrolling and pointer offsets.
local F=require("forma")
local clip
local e=F.editor {text="A🙂 beta",limit=10,clipboard={
    read=function() return clip end,write=function(s) clip=s end},
    validate=function(s) return not s:find("!") end}
e:key("left",true)
assert(e.caret==3)
e:select(1,2)
assert(e:key("x",true) and clip=="🙂" and e:value()=="A beta")
assert(e:key("v",true) and e:value()=="A🙂 beta")
assert(e:undo() and e:redo())
assert(not e:textinput("!") and not e:textinput(string.char(192,128)))
e:key("end")
e:compose("文",0,1)
assert(e:value()=="A🙂 beta")
assert(e:textinput("文字ab") and e:value()=="A🙂 beta文字a")
local g=require("tests.support.graphics.recorder")()
love={graphics=g}
g.print,g.setFont,g.intersectScissor=function() end,function() end,function() end
g.getFont=function() return {getWidth=function(_,s) return #s*10 end,getHeight=function() return 10 end} end
local ui=F.new()
local field=ui:mount(F.textarea {id="entry",width=42,height=20})
local edit=F.editor {multiline=true,text="test\nabcdef\n123456"}:bind(field)
ui:focus(field)
ui:draw()
assert(edit.view.dy==10 and edit.view.dx==20)
edit:pointer(0,12)
assert(edit.caret==14)
ui:draw()
edit:pointer(10,12,true)
assert(edit:selected()=="3")
edit:key("return")
assert(edit:value()=="test\nabcdef\n12\n456")
