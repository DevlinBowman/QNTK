-- Project motion onto a caller-selected grid while preserving the fitted
-- sprite size. Each destination sample addresses one original texel.
local Grid = require("forma.geometry.pixels")
local Motion = {}

-- An optional drag attachment gives each grab its own pixel history.
-- Keep a small dead band around half steps to reject boundary chatter.
function Motion.stabilize(pose,_,state)
    pose.pixelHistory = state
end

local function snap(value,pitch,origin,history,axis)
    local position = (value-origin)/pitch
    local previous = history and history[axis]
    if previous and math.abs(position-previous)<.625 then return origin+previous*pitch end
    local step = math.floor(position+.5)
    if history then history[axis] = step end
    return origin+step*pitch
end

-- A subdivision is one motion sample. Screen density follows the active
-- target, including its viewport scale and DPI, rather than the window size.
local function subdivisions(mode,pitch,g)
    if mode==nil or mode=="native" then return 1 end
    assert(mode=="fine" or mode=="screen","unknown pixel motion mode")
    local _,_,sx,sy = Grid.axes(g)
    assert(sx and math.abs(math.abs(sx)-math.abs(sy))<1e-7,"expected uniform pixel grid")
    local physical = math.max(1,math.floor(math.abs(sx)*pitch+.5))
    if mode=="fine" then return math.min(2,physical) end
    return physical
end

local function center(pose,box,step,c,s,g)
    local history = pose.pixelHistory
    if history and history.step~=step then
        history.x,history.y,history.step = nil,nil,step
    end
    local cx,cy = box.w/2,box.h/2
    local dx,dy = cx-pose.u*box.w,cy-pose.v*box.h
    local baseX,baseY = Grid.origin(pose.startX+dx,pose.startY+dy,g)
    local x = snap(pose.x+(c*dx-s*dy)*pose.scale,step,baseX,history,"x")
    local y = snap(pose.y+(s*dx+c*dy)*pose.scale,step,baseY,history,"y")
    -- Fine steps may split an odd physical pitch. Keep quad edges integral.
    return Grid.origin(x,y,g)
end

function Motion.project(pose,box,w,h,pitch,g,mode)
    local steps = subdivisions(mode,pitch,g)
    local c,s = math.cos(pose.angle),math.sin(pose.angle)
    local x,y = center(pose,box,pitch/steps,c,s,g)
    -- Leave room for a one-pixel outline after rotation.
    local width = 2+2*math.ceil((math.abs(c)*w+math.abs(s)*h)*pose.scale/2)
    local height = 2+2*math.ceil((math.abs(s)*w+math.abs(c)*h)*pose.scale/2)
    local inverse = 1/(pose.scale*steps)
    local transform = {width*steps,height*steps,c*inverse,s*inverse}
    return x,y,width*pitch,height*pitch,transform,steps
end

Motion.shader = [[
extern vec4 pixelMotion;

vec2 sourcePixel(vec2 uv, vec2 size, vec2 offset) {
    if (pixelMotion.x == 0.0) return floor(uv*size)+offset;
    vec2 span = pixelMotion.xy;
    vec2 p = floor(uv*span)+offset+0.5-span*0.5;
    vec2 localPoint = vec2(dot(p,pixelMotion.zw),
                           dot(p,vec2(-pixelMotion.w,pixelMotion.z)));
    return floor(localPoint+size*0.5);
}
]]

return Motion
