-- Bind geometry once per invocation and return ordinary Forma playback
-- plans. Each sampler owns just its designated channels and no clock state.
local R = require("forma.prefabs.motion.recipe")
local space = require("forma.prefabs.spatial")
local Motion = {}

local function fall(spec)
    local a,b = R.segment(spec)
    return function(t)
        return R.position(a,b,t)
    end
end

-- Constant acceleration, including unequal launch and landing elevations.
local function parabola(a,b,peak)
    assert(peak<=math.min(a.y,b.y),"apex must be above both endpoints")
    local rise,drop = math.sqrt(a.y-peak),math.sqrt(b.y-peak)
    return function(t)
        if t==0 then return {x=a.x,y=a.y} end
        if t==1 then return {x=b.x,y=b.y} end
        return {x=a.x+(b.x-a.x)*t,y=peak+(rise-(rise+drop)*t)^2}
    end
end

local function arc(spec)
    local a,b = R.segment(spec)
    local peak = spec.peak or math.min(a.y,b.y)-(spec.height or 64)
    return parabola(a,b,peak)
end

local function bounce(spec)
    local at = spec.at
    local p = at and space.center(at) or R.origin(spec)
    return parabola(p,p,p.y-(spec.height or 6))
end

local function spin(spec)
    local radians = 2*math.pi*spec.turns
    local start = spec.angle
    return function(t)
        if t==1 and spec.turns%1==0 then return {angle=start} end
        return {angle=start+radians*t}
    end
end

Motion.fall = R.define({duration=.12,ease=require("forma.prefabs.motion.ease").quadIn},fall)
Motion.arc = R.define({duration=.42,height=64},arc)
Motion.bounce = R.define({duration=.10,height=6},bounce,{
    height={min=0,unit="units"},
})
Motion.spin = R.define({duration=.42,turns=1,angle=0},spin)
return Motion
