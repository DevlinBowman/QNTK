-- Describe deformation in local artwork space. A pivot is a fraction
-- of the artwork, independent of layout and any rendering padding.
local R = require("forma.prefabs.motion.recipe")
local E = {}

local function axes(s)
    local horizontal = s.axis=="x"
    assert(horizontal or s.axis=="y","expected x or y axis")
    local x,y = s.pivot.u,s.pivot.v
    return function(length)
        assert(length>0,"expected positive deformation")
        local cross = length^(-s.volume)
        return {scaleX=horizontal and length or cross,scaleY=horizontal and cross or length,
            pivotX=x,pivotY=y}
    end
end

local function elastic(defaults,curve,fields)
    defaults.volume = defaults.volume or .8
    defaults.axis = "y"
    defaults.pivot = defaults.pivot or {u=.5,v=.5}
    fields = fields or {}
    fields.volume = {min=0,max=1}
    fields.amount = fields.amount or {min=0,max=1,exclusiveMax=true}
    return R.define(defaults,function(s)
        if defaults.compress then
            assert(s.compress>0 and s.pause>=0 and s.extend>0
                and s.compress+s.pause+s.extend<1,"invalid squash and stretch phases")
        end
        local scale = axes(s)
        return function(t) return scale(curve(s,t)) end
    end,fields)
end

local function bell(s,t)
    if s.hold then return R.smooth(t) end
    return math.sin(math.pi*t)^2
end

E.squash = elastic({duration=.14,amount=.24},function(s,t)
    return 1-s.amount*bell(s,t)
end)
E.stretch = elastic({duration=.16,amount=.18},function(s,t)
    return 1+s.amount*bell(s,t)
end,{amount={min=0}})
E.squashStretch = elastic({duration=.18,amount=.24,stretch=.14,compress=.25,pause=.18,extend=.32},
    function(s,t)
        local a,b = s.compress,s.compress+s.pause
        local c = b+s.extend
        if t<a then return 1-s.amount*R.smooth(t/a) end
        if t<b then return 1-s.amount end
        if t<c then return R.lerp(1-s.amount,1+s.stretch,R.smooth((t-b)/(c-b))) end
        return 1+s.stretch*(1-R.smooth((t-c)/(1-c)))
    end,{stretch={min=0}})

E.jiggle = elastic({duration=.48,amount=.16,cycles=4,decay=4},function(s,t)
    return 1+s.amount*math.sin(2*math.pi*s.cycles*t)*math.exp(-s.decay*t)*(1-t)
end)
E.crumple = elastic({duration=.32,amount=.55,volume=.25},function(s,t)
    return 1-s.amount*bell(s,t^.6)
end)

E.press = elastic({duration=.085,amount=.12,volume=.35,pivot={u=.5,v=1}},function(s,t)
    return 1-s.amount*R.smooth(t)
end)
E.releaseSpring = elastic({duration=.32,amount=.12,volume=.35,cycles=1.6,decay=3,pivot={u=.5,v=1}},function(s,t)
    return 1-s.amount*math.cos(2*math.pi*s.cycles*t)*math.exp(-s.decay*t)*(1-t)
end)

local function swell(sign)
    return R.define({duration=.34,amount=.25,settle=.12},function(s)
        return function(t)
            local bump = math.sin(math.pi*t)*(1-t)
            return {scale=1+sign*s.amount*bump*2-s.settle*math.sin(3*math.pi*t)*t*(1-t)}
        end
    end)
end
E.inflate,E.deflate = swell(1),swell(-1)

local function warp(channel,amount)
    return R.define({duration=.4,amount=amount,pivot={u=.5,v=1}},function(s)
        return function(t)
            return {[channel]=s.amount*bell(s,t),pivotX=s.pivot.u,pivotY=s.pivot.v}
        end
    end)
end
E.shear = warp("shear",.22)
E.bend = warp("bend",.28)
E.ripple = R.define({duration=.55,amount=.08,waves=2,cycles=1},function(s)
    return function(t)
        return {wave=s.amount*math.sin(math.pi*t),phase=t*s.cycles,waves=s.waves}
    end
end)

-- Map an artwork point for a mesh or point renderer. Coordinates are
-- measured from the top left before translation into the scene.
function E.transform(p,w,h,x,y)
    local px,py = (p.pivotX or .5)*w,(p.pivotY or .5)*h
    local dx,dy = x-px,y-py
    local u = dy/h
    local wave = (p.wave or 0)*math.sin(2*math.pi*((p.waves or 1)*u-(p.phase or 0)))
    local offset = (p.bend or 0)*u*u*w+(p.shear or 0)*dy+wave*w
    dx = (dx*(p.scaleX or 1)+offset)*(p.scale or 1)
    dy = dy*(p.scaleY or 1)*(p.scale or 1)
    local c,s = math.cos(p.angle or 0),math.sin(p.angle or 0)
    return px+c*dx-s*dy+(p.offset_x or 0),py+s*dx+c*dy+(p.offset_y or 0)
end

return E
