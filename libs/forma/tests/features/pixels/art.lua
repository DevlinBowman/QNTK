-- Check transparent stamping, one-pass borders, palette isolation and
-- retention when a frame or palette changes.
local F=require("forma")
local g=require("tests.support.graphics.recorder")()
love={graphics=g}
local palette={a={1,0,0,.5},b={0,1,0}}
local Icon=F.pixelart {palette=palette,frames={
    {rows={"aaa","a.a","aaa"}},
    {width=3,height=3,draw=function(p)
        p:polygon({0,0,3,0,3,3,0,3},"a")
        p:rect(0,0,3,3,"b",true)
        p:dot(1,1,nil)
    end}}}
palette.a[1]=0
local ui=F.new()
local icon=ui:mount(Icon {width=12,height=12})
ui:draw()
assert(#g.calls==4 and g.calls[1].color[1]==1 and g.calls[1].width==12)
local before=ui:stats().solves
icon:set("frame",2)
ui:draw()
assert(#g.calls==8 and g.calls[5].color[2]==1)
icon:set("palette",F.palette{a={1,1,1},b={0,0,1}})
ui:draw()
assert(g.calls[9].color[3]==1 and ui:stats().solves==before)
assert(not pcall(icon.set,icon,"palette",F.palette{a={1,0,0}}))
assert(not pcall(icon.set,icon,"frame",1.5))
