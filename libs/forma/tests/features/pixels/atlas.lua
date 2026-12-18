-- Verify a trimmed array export against independent placement, exposure
-- and mirroring expectations without opening Aseprite or loading files.
local F=require("forma")
local g=require("tests.support.graphics.surfaces")()
local function frame(x,ms,dx)
    return {frame={x=x,y=3,w=4,h=5},spriteSourceSize={x=dx,y=1},
        sourceSize={w=8,h=8},duration=ms}
end
local data={frames={frame(1,100,2),frame(9,150,1),frame(27,250,3)},
    meta={frameTags={{name="walk",from=0,to=2,direction="forward"}}}}
local sheet,tags=F.aseprite(F.assets{name="example"},"actor",{path="actors",pixel=true},data)
local clip=sheet:clip(tags.walk)
assert(clip:preview(.19).frame==1 and clip:preview(.2).frame==2 and clip:preview(.5).frame==3)
assert(sheet:clip {first=2,last=3,direction="reverse"}:preview(0).frame==3)
local ui=F.new {resources=F.resources {graphics=g}}
local a=ui:mount(F.pixel_sprite {source=sheet,width=24,height=32,anchor_y=1})
local draw=g.draw
local x,y,s
function g.draw(obj,quad,u,v,angle,scale)
    x,y,s=u,v,scale
    draw(obj,quad)
end
sheet:describe().frames.regions[1].x=0
ui:draw()
assert(x==6 and y==11 and s==3 and g.regions[1].x==1)
a:set("flip_x",true)
local player=F.player(ui)
player:play(clip {target=a},{owner=a})
player:advance(.11)
ui:draw()
assert(x==21 and s==-3 and g.regions[2].x==9 and #g.images==1)
ui:unmount()
local custom=sheet:clip {order={3,1,3,2},durations={.1,.2,.1,.1}}
assert(custom:preview(.05).frame==3 and custom:preview(.25).frame==1)
assert(custom:preview(.7).frame==3 and custom:preview(.85).frame==2)
a=ui:mount(F.pixel_sprite {source=sheet,width=32,height=16,pivot_x=3,anchor_x=.5})
ui:draw()
assert(x==14 and s==2)
a:set("flip_x",true)
ui:draw()
assert(x==18 and s==-2)
