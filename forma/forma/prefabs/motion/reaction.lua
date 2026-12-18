-- Deterministic one-shot reactions. Sample noise by time and seed so
-- previewing a frame never consumes random state or alters gameplay.
local R = require("forma.prefabs.motion.recipe")
local F = require("forma")
local I = require("forma.prefabs.inputs")
local A = {}
local tau = math.pi*2

local function noise(i,seed)
    local n = math.sin(i*127.1+seed*311.7)*43758.5453
    return (n-math.floor(n))*2-1
end

local function vibrate(defaults,wave)
    return R.define(defaults,function(s)
        return function(t)
            local x,y = wave(t*s.cycles,s.seed)
            local envelope = s.amount*(1-t)^s.decay
            return {offset_x=envelope*x,offset_y=envelope*y*s.vertical}
        end
    end)
end

A.shake = vibrate({duration=.32,amount=6,cycles=15,vertical=.8,decay=1.5,seed=1},
    function(n,seed)
        local i = math.floor(n)
        return R.lerp(noise(i,seed),noise(i+1,seed),n-i),
            R.lerp(noise(i,seed+1),noise(i+1,seed+1),n-i)
    end)
A.rattle = vibrate({duration=.24,amount=4,cycles=10,vertical=.35,decay=.6,seed=3},
    function(n,seed)
        local i = math.floor(n)
        return (-1)^i*(.7+.3*noise(i,seed)),noise(i,seed+1)
    end)
A.shudder = vibrate({duration=.6,amount=1.5,cycles=16,vertical=.5,decay=.2},
    function(n) return math.sin(tau*n),math.sin(tau*n*1.6) end)

A.punch = R.define({duration=.22,distance=10,direction={x=1,y=0},attack=.18},function(s)
    local x,y = R.direction(s)
    assert(s.attack>0 and s.attack<1,"expected attack in (0,1)")
    return function(t)
        local d = s.distance*(t<s.attack and t/s.attack or ((1-t)/(1-s.attack))^3)
        return {offset_x=x*d,offset_y=y*d}
    end
end)

A.stagger = R.define({duration=.48,distance=12,angle=.32,steps=2},function(s)
    return function(t)
        local sway = math.sin(tau*s.steps*t)*(1-t)
        return {offset_x=s.distance*(math.sin(math.pi*t)+.25*sway),angle=s.angle*sway}
    end
end)
A.flinch = R.define({duration=.19,angle=-.16,amount=.09,distance=5},function(s)
    return function(t)
        local jolt = math.sin(math.pi*math.sqrt(t))^2
        return {offset_x=-s.distance*jolt,scale=1-s.amount*jolt,angle=s.angle*jolt}
    end
end)
A.pop = R.define({duration=.19,amount=.24,attack=.32},function(s)
    assert(s.attack>0 and s.attack<1,"expected attack in (0,1)")
    return function(t)
        local a = t<s.attack and t/s.attack or (1-t)/(1-s.attack)
        return {scale=1+s.amount*R.smooth(a)}
    end
end)
A.wobble = R.define({duration=.5,amount=.15,angle=.24,cycles=2.5,decay=2},function(s)
    return function(t)
        local a = math.sin(t*tau*s.cycles)*math.exp(-s.decay*t)*(1-t)
        return {angle=s.angle*a,scaleX=1+s.amount*a,scaleY=1-s.amount*a}
    end
end)

-- Insert a hold between chosen phases. Parallel tracks remain independent.
local hold = {duration=.045,speed=1}
A.hitstop = I.constructor(hold,function(options)
    local spec = I.merge(hold,options)
    return function(use)
        use = use or {}
        local duration = I.timing {
            duration=I.resolve(spec.duration,use),speed=I.resolve(spec.speed,use),
        }
        return F.delay(duration,spec.clock or use.clock)
    end
end)
return A
