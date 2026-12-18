-- Move a selected unit without rebuilding its floor or losing the live
-- sprite handle. Check all four texture quadrants against expected inks.
local F=require("forma")
local g=require("tests.support.graphics.text").graphics()
local board=F.grid.arena {width=48,height=16,rows=1,columns=3}
local palette={a={1,0,0},b={0,1,0}}
local ground=board:paint {palette=palette,tile=function(p,spot,path)
    p:texture(path,{"ab","ba"})
end}
local ui=F.new()
local root=ui:mount(board:view {layers={
    F.part("floor",F.bake(ground)),
    F.part("cursor",board:highlight {color={1,1,1},outline=true}),
    F.part("piece",board:piece {spot="1:1",body=F.part("unit",F.meter {width=4,height=4})}),
}})
local unit=root:part("unit")
ui:draw()
assert(g.calls[1].color[1]==1 and g.calls[2].color[2]==1)
assert(g.calls[49].color[2]==1 and g.calls[50].color[1]==1)
local bakes=ui:stats().bakes
root:part("cursor"):set("spot","1:3")
root:part("piece"):set("spot","1:2")
ui:draw()
assert(unit==root:part("unit") and unit:bounds("root").x==22)
assert(ui:stats().bakes==bakes)
assert(not pcall(root:part("piece").set,root:part("piece"),"spot","1:4"))
