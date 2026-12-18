-- Attach manipulation responses to F.drag. Position-dependent targets
-- may be visits or functions of the current pose and pointer sample.
local I = require("forma.prefabs.inputs")
local space = require("forma.prefabs.spatial")
local H = {}

local function behavior(defaults,update)
    return I.constructor(defaults,function(options)
        local settings = I.merge(defaults,options)
        return function(pose,sample,state)
            update(settings,pose,sample,state)
        end
    end)
end

local function reference(s,p,sample)
    local anchor = s.anchor
    if type(anchor)=="function" then
        anchor = anchor(p,sample)
        if not anchor then return end
    end
    return anchor and space.center(anchor) or space.point(p.startX,p.startY)
end

local function radial(defaults,distance)
    defaults.anchor = false
    return behavior(defaults,function(s,p,sample)
        local a = reference(s,p,sample)
        if not a then return end
        local dx,dy = p.x-a.x,p.y-a.y
        local d = math.sqrt(dx*dx+dy*dy)
        if d==0 then return end
        local ratio = distance(s,d)/d
        p.x,p.y = a.x+dx*ratio,a.y+dy*ratio
    end)
end

H.rubberBand = radial({length=60,resistance=1},function(s,d)
    assert(s.length>0 and s.resistance>=0,"invalid rubber band")
    return d/(1+s.resistance*d/s.length)
end)
H.tether = radial({length=60},function(s,d)
    assert(s.length>=0,"invalid tether length")
    return math.min(s.length,d)
end)

local function field(sign)
    return radial({radius=70,strength=.75,falloff=2},function(s,d)
        assert(s.radius>0 and s.falloff>0,"invalid field")
        local weight = math.max(0,1-d/s.radius)^s.falloff
        local reach = sign<0 and d or s.radius
        return math.max(0,d+sign*s.strength*reach*weight)
    end)
end
H.magnetism,H.repulsion = field(-1),field(1)

H.dragLag = behavior({response=18},function(s,p,sample,state)
    assert(s.response>0,"expected positive response")
    local a = 1-math.exp(-s.response*sample.dt)
    local x,y = state.x or p.startX,state.y or p.startY
    state.x,state.y = x+(p.x-x)*a,y+(p.y-y)*a
    p.x,p.y = state.x,state.y
end)
H.pickupPop = behavior({duration=.18,amount=.15},function(s,p,sample)
    assert(s.duration>0,"expected positive duration")
    local t = math.min(1,sample.elapsed/s.duration)
    p.scale = p.scale*(1+s.amount*math.sin(math.pi*t)^2)
end)
H.tilt = behavior({angle=.3,response=16},function(s,p,sample)
    p.angle = p.angle+(2*sample.u-1)*s.angle*(1-math.exp(-s.response*sample.elapsed))
end)
H.peel = behavior({distance=60,angle=.5,height=6},function(s,p)
    assert(s.distance>0,"expected positive peel distance")
    local amount = math.min(1,math.max(0,p.startY-p.y)/s.distance)
    local edge = p.u<.5 and 1 or -1
    p.angle = p.angle+edge*s.angle*amount
    p.y = p.y-s.height*amount
    p.bend = edge*s.angle*amount
end)
H.dangle = behavior({gravity=38,damping=5,travel=.007,limit=1.25},function(s,p,sample,state)
    local angle = state.angle or 0
    local velocity = (state.velocity or 0)+sample.dx*s.travel*s.gravity
    local dt = math.min(sample.dt,.5)
    local steps = math.max(1,math.ceil(dt*120))
    local h = dt/steps
    for _=1,steps do
        velocity = (velocity-s.gravity*math.sin(angle)*h)*math.exp(-s.damping*h)
        angle = math.max(-s.limit,math.min(s.limit,angle+velocity*h))
    end
    state.angle,state.velocity = angle,velocity
    p.angle = p.angle+angle
end)

-- Release may deliver movement with no intervening tick. Use the limit
-- of (1-decay)/dt at zero to include that impulse exactly once.
H.velocity = behavior({response=22},function(s,p,sample,state)
    assert(s.response>0 and s.response<math.huge,"expected positive response")
    local v = state.velocity or {x=0,y=0}
    local decay = math.exp(-s.response*sample.dt)
    local gain = sample.dt>0 and (1-decay)/sample.dt or s.response
    v.x,v.y = v.x*decay+sample.dx*gain,v.y*decay+sample.dy*gain
    state.velocity,p.velocity = v,v
end)

return H
