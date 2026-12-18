-- Bind a reusable declaration to a drag source. Allocate presentation
-- state only when its gesture is accepted, independently for each grab.
local Handles = require("forma.foundation.handles")
local wrap,read = Handles.family("Forma drag")
local Drag = {}
local fields = {anchor=true,threshold=true,hold=true,capture=true,behaviors=true,present=true}

local function recipe(spec)
    local config = {}
    for key,value in pairs(spec) do
        assert(fields[key],"unknown drag field "..tostring(key))
        config[key] = value
    end
    local anchor = spec.anchor or "grab"
    assert(spec.behaviors==nil or type(spec.behaviors)=="table","expected a list of drag behaviors")
    assert(anchor=="grab" or anchor=="center","expected grab or center anchor")
    assert(spec.present==nil or type(spec.present)=="function","expected a drag presenter")
    assert(not spec.capture or spec.capture=="on_press" or spec.capture=="on_claim","invalid drag capture")
    if spec.threshold then assert(spec.threshold>0 and spec.threshold<math.huge,"invalid drag threshold") end
    if spec.hold then assert(spec.hold>=0 and spec.hold<math.huge,"invalid drag hold") end
    config.behaviors = {}
    local count = 0
    for i,behavior in pairs(spec.behaviors or {}) do
        assert(type(i)=="number" and i>0 and i%1==0,"invalid drag behavior index")
        assert(type(behavior)=="function","expected a drag behavior")
        config.behaviors[i] = behavior
        count = count+1
    end
    for i=1,count do assert(config.behaviors[i],"missing drag behavior "..i) end
    return wrap(config)
end

function Drag.install(F)
    F.drag = recipe
    function F.draggable(handle,drag)
        assert(read(drag),"expected F.drag")
        return F.attach(handle,"drag",drag)
    end
end

function Drag.config(owner)
    local drag = owner:behavior("drag")
    if drag then return assert(read(drag),"expected F.drag") end
end

-- Translate the grip through a caller's optional sprite fit. The result
-- is the argument list after a drawable or quad in love.graphics.draw.
local function placement(pose,width,height,x,y,sx,sy)
    sx = sx or 1
    sy = sy or sx
    local ox = (pose.u*width-(x or 0))/sx
    local oy = (pose.v*height-(y or 0))/sy
    return pose.x,pose.y,pose.angle,sx*pose.scale,sy*pose.scale,ox,oy
end

function Drag.start(config,gesture)
    local centered = config.anchor=="center"
    local u,v = centered and .5 or gesture.u,centered and .5 or gesture.v
    local sample = {x=gesture.x,y=gesture.y,elapsed=0,u=u,v=v}
    local states = {}
    for i=1,#config.behaviors do states[i] = {} end
    return {sample=sample,states=states,behaviors=config.behaviors,present=config.present,
        pose={placement=placement,u=u,v=v,key=gesture.source.key,owner=gesture.source.owner,
            startX=gesture.x,startY=gesture.y}}
end

function Drag.update(drag,x,y,dt)
    local sample,pose = drag.sample,drag.pose
    sample.dx,sample.dy = x-sample.x,y-sample.y
    sample.x,sample.y,sample.dt = x,y,dt
    sample.elapsed = sample.elapsed+dt
    pose.x,pose.y,pose.angle,pose.scale,pose.elapsed = x,y,0,1,sample.elapsed
    for i,behavior in ipairs(drag.behaviors) do behavior(pose,sample,drag.states[i]) end
    if drag.present then drag.present(pose) end
end

return Drag
