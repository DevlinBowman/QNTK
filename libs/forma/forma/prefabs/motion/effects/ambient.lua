-- Supply repeatable idle samples and directional poses. Loops are an
-- explicit option so every idle can also play for a single finite cycle.
local R = require("forma.prefabs.motion.recipe")
local A = {}
local tau = math.pi*2

local function periodic(defaults,pose)
    defaults.phase,defaults.cycles = 0,defaults.cycles or 1
    return R.define(defaults,function(s)
        return function(t)
            local phase = (s.phase+s.cycles*t)%1
            return pose(s,phase*tau,phase)
        end
    end)
end

A.breathe = periodic({duration=2.2,amount=.045,chest=.4},function(s,t)
    local a = s.amount*(1-math.cos(t))*.5
    return {scaleY=1+a,scaleX=1+a*s.chest,pivotX=.5,pivotY=1}
end)
A.sway = periodic({duration=2,angle=.09,pivot={u=.5,v=1}},function(s,t)
    return {angle=s.angle*math.sin(t),pivotX=s.pivot.u,pivotY=s.pivot.v}
end)
A.float = periodic({duration=2.6,width=4,height=3},function(s,t)
    return {offset_x=s.width*math.sin(t),offset_y=s.height*math.sin(t*2)}
end)
A.hover = periodic({duration=1.4,height=6,amount=1.4},function(s,t)
    return {offset_y=-s.height+s.amount*math.sin(t)}
end)
A.twitch = periodic({duration=1.3,amount=3,active=.14},function(s,_,p)
    assert(s.active>0 and s.active<=1,"invalid twitch interval")
    local f = math.min(p/s.active,1)
    return {offset_x=s.amount*math.sin(tau*f)*(1-f)}
end)
A.fidget = periodic({duration=3,amount=2,angle=.09,active=.4},function(s,_,p)
    assert(s.active>0 and s.active<=1,"invalid fidget interval")
    local a = math.min(p/s.active,1)*tau
    return {offset_x=s.amount*math.sin(2*a),offset_y=-s.amount*math.sin(a)^2,
        angle=s.angle*math.sin(a)}
end)
A.pulse = periodic({duration=.8,property="scale",base=1,amount=.12},function(s,t)
    return {[s.property]=s.base+s.amount*(1-math.cos(t))*.5}
end)
A.restlessness = periodic({duration=3,cycles=1,amount=4,frequency=8},function(s,_,p)
    local a = tau*s.frequency*p
    return {offset_x=s.amount*p*math.sin(a),offset_y=-s.amount*p*math.sin(a*2)^2}
end)

A.lean = R.define({duration=.2,angle=.17,away=false},function(s)
    local a,b = R.segment(s)
    local side = b.x==a.x and 0 or (b.x<a.x and -1 or 1)
    local angle = side*(s.away and -s.angle or s.angle)
    return function(t) return {angle=angle*R.smooth(t),pivotX=.5,pivotY=1} end
end)
local atan2 = rawget(math,"atan2") or function(y,x) return math.atan(y,x) end
A.lookAt = R.define({duration=.16,angle=0,facing=0},function(s)
    local a,b = R.segment(s)
    local delta = 0
    if a.x~=b.x or a.y~=b.y then delta = atan2(b.y-a.y,b.x-a.x)-s.facing-s.angle end
    delta = (delta+math.pi)%tau-math.pi
    return function(t) return {angle=s.angle+t*delta} end
end)
return A
