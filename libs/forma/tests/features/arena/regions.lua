-- Cover transformed polygon picks through direct and cached channels,
-- including clipped corners, backing-canvas reuse and detached snapshots.
local F=require("forma")
love={graphics=require("tests.support.graphics.text").graphics()}
local diamond={0,5,5,0,10,5,5,10}
local Face=F.visual {width=10,height=10,draw=function(_,region)
    region("cell",0,0,10,10,"spot",1,diamond)
end}
local ui=F.new()
ui:mount(F.viewport {width=14,height=14,F.layer {scale=2,body=F.bake(Face{})}})
ui:draw()
local pointer=F.pointer(ui,"spot")
pointer:refresh()
assert(not ui:hit(1,1,"spot") and not pointer:pick(1,1))
assert(ui:hit(10,10,"spot")=="cell" and pointer:pick(10,10)=="cell")
assert(not pointer:pick(15,10))
ui:regions("spot")[1].polygon[1]=300
ui:draw()
for i=0,19 do
    for j=0,19 do assert(ui:hit(i+.5,j+.5,"spot")==pointer:pick(i+.5,j+.5)) end
end
