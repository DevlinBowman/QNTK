-- Bind whole placements to travel paths. Every path uses logical units
-- and seconds so the same choreography can move any mounted visual.
local R = require("forma.prefabs.motion.recipe")
local path = require("forma.prefabs.motion.paths.trajectories")
local space = require("forma.prefabs.spatial")
local T = {}
local tau = math.pi*2

T.hop = R.define({duration=.23,height=18},function(s)
    local a,b = R.segment(s)
    return function(t)
        local p = R.position(a,b,t)
        p.y = p.y-s.height*4*t*(1-t)
        return p
    end
end)
T.skip = R.define({duration=.72,height=32,count=3,decay=.65},function(s)
    local a,b = R.segment(s)
    assert(s.count>0 and s.count%1==0 and s.decay>0,"invalid skip")
    return function(t)
        local n = math.floor(t*s.count)
        local f = t*s.count-n
        local k = s.decay
        local d = k==1 and t or (1-k^n+f*k^n*(1-k))/(1-k^s.count)
        local p = R.position(a,b,d)
        p.y = p.y-4*s.height*k^n*f*(1-f)
        return p
    end
end)
T.toss = R.define({duration=.5,height=70,turns=1},function(s)
    local arc = path.arc {height=s.height,peak=s.peak}:clip {from=R.origin(s),to=s.to}
    local spin = path.spin {turns=s.turns}:clip()
    return function(t)
        local p = arc:preview(t)
        p.angle = spin:preview(t).angle
        return p
    end
end)
T.tumble = R.define({duration=.6,turns=1.5,wobble=.45,cycles=3},function(s)
    return function(t)
        return {angle=t*tau*s.turns+s.wobble*math.sin(tau*s.cycles*t)}
    end
end)
T.roll = R.define({duration=.55,radius=12,angle=0},function(s)
    local a,b = R.segment(s)
    assert(s.radius>0,"expected positive radius")
    local turn = space.distance(a,b)/s.radius*(b.x<a.x and -1 or 1)
    return function(t)
        local p = R.position(a,b,t)
        p.angle = s.angle+t*turn
        return p
    end
end)

local function revolve(s)
    local center = space.center(assert(s.around,"expected orbit center"))
    return function(t)
        local angle = s.angle+tau*s.turns*t
        local r = R.lerp(s.radius,s.finish or s.radius,t)
        return {x=center.x+r*math.cos(angle),y=center.y+r*s.aspect*math.sin(angle)}
    end
end
T.orbit = R.define({duration=1,radius=30,aspect=1,turns=1,angle=0},revolve)
T.spiral = R.define({duration=1,radius=60,finish=0,aspect=1,turns=2,angle=0},revolve)

T.swoop = R.define({duration=.48,height=50},function(s)
    local a,b = R.segment(s)
    local c = s.control and space.center(s.control) or {x=a.x,y=b.y+s.height}
    return function(t)
        return R.position(R.position(a,c,t),R.position(c,b,t),t)
    end
end)
T.boomerang = R.define({duration=.8,width=40},function(s)
    local a,b = R.segment(s)
    local d = space.distance(a,b)
    assert(d>0,"expected distinct endpoints")
    return function(t)
        local p = R.position(a,b,(1-math.cos(t*tau))/2)
        local k = s.width*math.sin(t*tau)/d
        p.x,p.y = p.x-k*(b.y-a.y),p.y+k*(b.x-a.x)
        return p
    end
end)
T.ricochet = R.define({duration=.45,impact=.45,normal={x=0,y=-1},restitution=.7},function(s)
    local a,b = R.segment(s)
    local nx,ny = R.direction {direction=s.normal}
    assert(s.impact>0 and s.impact<1,"expected impact in (0,1)")
    local x,y = b.x-a.x,b.y-a.y
    local dot = x*nx+y*ny
    local ratio = (1-s.impact)/s.impact
    local c = space.offset(b,(x-(1+s.restitution)*dot*nx)*ratio,(y-(1+s.restitution)*dot*ny)*ratio)
    return function(t)
        if t<s.impact then return R.position(a,b,t/s.impact) end
        return R.position(b,c,(t-s.impact)/(1-s.impact))
    end
end)

T.slam = R.define({duration=.18,ease=function(t) return t^4 end},function(s)
    local a,b = R.segment(s)
    return function(t) return R.position(a,b,t) end
end)
T.flick = R.define({duration=.4,velocity={x=160,y=-120},gravity=550},function(s)
    local a = R.origin(s)
    local v = s.velocity
    local dx,dy = v.x*s.duration,v.y*s.duration
    return function(t)
        return {x=a.x+dx*t,y=a.y+dy*t+.5*s.gravity*(s.duration*t)^2}
    end
end)
T.catch = R.define({duration=.26,velocity={x=80,y=0}},function(s)
    local a,b = R.segment(s)
    local dx,dy = s.velocity.x*s.duration,s.velocity.y*s.duration
    return function(t)
        local p = R.position(a,b,R.smooth(t))
        local factor = t*(1-t)^2
        p.x,p.y = p.x+dx*factor,p.y+dy*factor
        return p
    end
end)
return T
