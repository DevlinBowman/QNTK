-- Check the same relationships on explicit points, plane slots and live
-- visits. Captures must remain useful after the original visit retires.
local F = require("forma")
local S = require("forma.prefabs.spatial")

local function at(point,x,y)
    assert(math.abs(point.x-x)<1e-8 and math.abs(point.y-y)<1e-8)
end

return function()
    local ui = F.new()
    local box = {x=25,y=30,w=50,h=20}
    local plane = F.plane {w=120,h=80}
    local Tile = F.visual {width=50,height=20,draw=function() end}
    plane:add(box,F.layer {body=Tile {}})
    local tile = ui:mount(plane:build()):child(1)
    local home = S.capture(tile)
    at(S.center(box),50,40)
    at(S.anchor(tile,.8,1),65,50)
    tile:set("offset_y",5)
    at(S.center(tile),50,45)
    at(S.center(home),50,40)
    at(S.nextRow(S.point(45,30),tile),45,35)
    at(S.nextRow(S.point(45,35),tile),45,55)
    at(S.nextRow(S.point(45,-5),tile),45,15)
    assert(not S.nearest(home,{}))
    assert(S.nearest(home,{S.point(50,80),tile})==tile)
    assert(S.nearest(S.point(50,42.5),{tile,home})==tile)
    at(S.contact(S.point(50,0),home,{radius=10}),50,30)
    local grip = {x=0,y=10,u=0,v=.5,scale=2,angle=math.pi/2}
    local center = S.reanchor(grip,box,.5,.5)
    at(center,0,60)
    at(S.reanchor(center,box,0,.5),0,10)
    ui:unmount()
    at(S.offset(home,1,2),51,42)
end
