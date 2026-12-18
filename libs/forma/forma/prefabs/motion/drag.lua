-- Independent drag effects share the current sample and compose in order.
-- Each attachment receives its own spring state for the duration of a grab.
local B = {}
local I = require("forma.prefabs.inputs")

local function options(defaults,fields)
    for key,value in pairs(fields or {}) do
        assert(defaults[key]~=nil,"unknown drag effect field "..tostring(key))
        assert(type(value)=="number" and math.abs(value)<math.huge,"invalid "..key)
        defaults[key] = value
    end
    if defaults.frequency then
        assert(defaults.frequency>0 and defaults.decay>=0 and defaults.limit>=0,"invalid drag spring")
    end
    return defaults
end

local function effect(defaults,build)
    return I.constructor(defaults,function(fields)
        return build(options(I.merge(defaults),fields))
    end)
end

-- Advance both components of a decaying sinusoid together so a slow
-- frame cannot destabilize the spring or change its settling time.
local function advance(motion,spec,distance,dt)
    local offset = (motion.offset or 0) + distance*spec.travel
    offset = math.max(-spec.limit,math.min(spec.limit,offset))
    local phase = spec.frequency*dt
    local c,s = math.cos(phase),math.sin(phase)
    local decay = math.exp(-spec.decay*dt)
    motion.offset = (offset*c+(motion.rebound or 0)*s)*decay
    motion.rebound = ((motion.rebound or 0)*c-offset*s)*decay
    return motion.offset
end

B.swing = effect({frequency=13,decay=5,travel=.006,limit=.38,tilt=.24},function(spec)
    return function(pose,sample,state)
        local lean = (.5-sample.u)*spec.tilt*(1-math.exp(-sample.elapsed*20))
        pose.angle = pose.angle+advance(state,spec,sample.dx,sample.dt)+lean
    end
end)

B.bob = effect({frequency=18,decay=7,travel=-.11,limit=7,amplitude=1.6,rate=6},function(spec)
    return function(pose,sample,state)
        local idle = spec.amplitude*math.sin(sample.elapsed*spec.rate)
        pose.y = pose.y+advance(state,spec,sample.dy,sample.dt)+idle*(1-math.exp(-sample.elapsed*20))
    end
end)

B.lift = effect({x=0,y=-3,scale=1.09,rate=20},function(spec)
    assert(spec.scale>0 and spec.rate>0,"invalid lift")
    return function(pose,sample)
        local amount = 1-math.exp(-sample.elapsed*spec.rate)
        pose.x,pose.y = pose.x+spec.x*amount,pose.y+spec.y*amount
        pose.scale = pose.scale*(1+(spec.scale-1)*amount)
    end
end)

return B
