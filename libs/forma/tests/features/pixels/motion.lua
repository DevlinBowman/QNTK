-- Verify source-pixel movement under a fractional viewport and HiDPI.
-- Rotation must fit the padded destination without changing the hit point.
local Motion = require("forma.standard.pixels.motion")
local Grid = require("forma.geometry.pixels")
local function whole(number)
    assert(math.abs(number-math.floor(number+.5))<1e-6)
end

local function resolution(g,box,pitch,pose)
    local _,_,width,height,base = Motion.project(pose,box,18,18,pitch,g)
    for mode,count in pairs({native=1,fine=2,screen=7}) do
        local x,y,w,h,t,steps = Motion.project(pose,box,18,18,pitch,g,mode)
        local left,top = g.transformPoint(x-w/2,y-h/2)
        whole(left*g.dpi)
        whole(top*g.dpi)
        assert(w==width and h==height and steps==count)
        assert(t[1]==base[1]*steps and t[2]==base[2]*steps)
        assert(math.abs(t[3]*steps-base[3])<1e-6 and math.abs(t[4]*steps-base[4])<1e-6)
        if mode=="screen" then
            pose.x = pose.x+pitch/count
            local moved = Motion.project(pose,box,18,18,pitch,g,mode)
            assert(math.abs((moved-x)*.873*g.dpi-1)<1e-6)
        end
    end
    assert(not pcall(Motion.project,pose,box,18,18,pitch,g,"unknown"))
    local _,_,_,_,_,steps = Motion.project(pose,box,18,18,1/(.873*g.dpi),g,"fine")
    assert(steps==1)
end

return function()
    local g = require("tests.support.graphics.canvas")()
    g.dpi = 2
    g.translate(11.3,5.1)
    g.scale(.873,.873)
    local box = {x=0,y=0,w=80,h=80}
    local _,_,pitch = Grid.fit(box,18,18,g)
    local pose = {x=191.1,y=220,startX=140,startY=220,u=.25,v=.75,scale=1.09,angle=.33}
    local x,y,w,h,t = Motion.project(pose,box,18,18,pitch,g)
    local left,top = g.transformPoint(x-w/2,y-h/2)
    whole(left*g.dpi)
    whole(top*g.dpi)
    whole(w/pitch)
    whole(h/pitch)
    assert(t[1]>=18*pose.scale*(math.cos(pose.angle)+math.sin(pose.angle)))
    assert(pose.x==191.1 and pose.y==220)
    pose.x = pose.x+pitch
    local moved = Motion.project(pose,box,18,18,pitch,g)
    assert(math.abs(moved-x-pitch)<1e-6)

    resolution(g,box,pitch,pose)
    local still = {x=0,y=0,startX=0,startY=0,u=.5,v=.5,angle=0,scale=1}
    Motion.stabilize(still,nil,{})
    local origin = Motion.project(still,box,18,18,pitch,g)
    for _,delta in ipairs({.49,.51,.52,.48}) do
        still.x = origin+pitch*delta
        assert(Motion.project(still,box,18,18,pitch,g)==origin)
    end
    still.x = origin+pitch*.7
    assert(math.abs(Motion.project(still,box,18,18,pitch,g)-origin-pitch)<1e-6)
end
