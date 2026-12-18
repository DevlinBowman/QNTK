-- Author relative impulses independently of absolute paths. A positive
-- direction points along the intended action, including during windup.
local R = require("forma.prefabs.motion.recipe")
local M = {}
local tau = 2*math.pi

local function impulse(defaults,curve)
    defaults.direction = {x=1,y=0}
    return R.define(defaults,function(s)
        local x,y = R.direction(s)
        return function(t)
            local d = s.distance*curve(t,s)
            return {offset_x=x*d,offset_y=y*d}
        end
    end)
end

M.anticipation = impulse({duration=.16,distance=8},function(t)
    return -math.sin(math.pi*t)^2
end)
M.windup = impulse({duration=.32,distance=12,tension=2},function(t,s)
    return -t^s.tension
end)
M.followThrough = impulse({duration=.28,distance=10,decay=2},function(t,s)
    return 4*t*(1-t)^s.decay
end)
M.recoil = impulse({duration=.22,distance=10,cycles=1.5,decay=4},function(t,s)
    return -math.sin(tau*s.cycles*t)*math.exp(-s.decay*t)*(1-t)
end)
M.knockback = impulse({duration=.22,distance=24,resistance=3},function(t,s)
    return 1-(1-t)^s.resistance
end)

local function seek(defaults,curve)
    return R.define(defaults,function(s)
        local a,b = R.segment(s)
        return function(t) return R.position(a,b,curve(t,s)) end
    end)
end

M.overshoot = seek({duration=.38,amount=1.7},function(t,s)
    return 1+(s.amount+1)*(t-1)^3+s.amount*(t-1)^2
end)
M.spring = seek({duration=.55,cycles=1.75,decay=5},function(t,s)
    return 1-math.cos(t*tau*s.cycles)*math.exp(-s.decay*t)*(1-t)
end)
M.skid = seek({duration=.36,friction=2},function(t,s) return 1-(1-t)^s.friction end)
M.snap = seek({duration=.085,sharpness=6},function(t,s) return 1-(1-t)^s.sharpness end)

M.inertialDrift = R.define({duration=.6,velocity={x=90,y=0},friction=4},function(s)
    local a = R.origin(s)
    local vx,vy = s.velocity.x,s.velocity.y
    return function(t)
        local dt = t*s.duration
        local d = s.friction==0 and dt or (1-math.exp(-s.friction*dt))/s.friction
        return {x=a.x+vx*d,y=a.y+vy*d}
    end
end)

local function rock(defaults,curve)
    defaults.pivot = defaults.pivot or {u=.5,v=1}
    return R.define(defaults,function(s)
        return function(t)
            return {angle=s.angle*curve(t,s),pivotX=s.pivot.u,pivotY=s.pivot.v}
        end
    end)
end
M.pendulum = rock({duration=1.8,angle=.6,cycles=2,decay=2,pivot={u=.5,v=0}},function(t,s)
    return math.sin(t*tau*s.cycles)*math.exp(-s.decay*t)
end)
M.topple = rock({duration=.42,angle=math.pi/2,gravity=2.5,pivot={u=1,v=1}},function(t,s)
    return t^s.gravity
end)
M.teeter = rock({duration=.9,angle=.2,cycles=2,bias=.5},function(t,s)
    return math.sin(math.pi*t)*(s.bias+math.sin(t*tau*s.cycles))
end)

return M
