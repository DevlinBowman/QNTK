-- Compose a replaceable approach, flight, turn and landing. Expose the
-- bound invocations so callers can reuse them or follow their markers.
local F = require("forma")
local space = require("forma.prefabs.spatial")
local motion = require("forma.prefabs.motion.paths.trajectories")
local methods = {}
local R = require("forma.prefabs.motion.recipe")
local I = require("forma.prefabs.inputs")

local function sequence(self,use)
    local parts = self:parts(use)
    local air = parts.flight
    if parts.rotation then air = F.parallel {air,parts.rotation} end
    local stages = {parts.approach}
    if parts.contact then stages[#stages+1] = parts.contact end
    stages[#stages+1] = air
    if parts.landing then stages[#stages+1] = parts.landing end
    return F.sequence(stages)
end

local wrap,read = R.family("Rebound",methods,sequence)

-- A released grip can supply tilt and scale. Plain point-to-point uses
-- need only position channels when rotation is omitted.
local function approach(spec,use)
    local plan,timing = R.bind(spec.approach,use)
    assert(timing.duration or not (use.from.angle or use.from.scale),
        "custom approach needs a duration to recover a held pose")
    local plans = {plan}
    local function recover(property,value,rest)
        if value==nil then return end
        local tween = F.tween {
            property=property,from=value,to=rest,clock=timing.clock,duration=timing.duration,
            ease=timing.ease,
        }
        plans[#plans+1] = tween {target=use.target}
    end
    recover("angle",use.from.angle,0)
    recover("scale",use.from.scale,1)
    if #plans==1 then return plans[1] end
    return F.parallel(plans)
end

function methods:parts(use)
    local spec = read(self)
    local target = use.target
    local clock = use.clock or spec.clock
    local from = use.from or spec.from
    if not from then from = space.point(target:presented("x"),target:presented("y")) end
    local hit = space.contact(from,use.against or spec.against,spec.contact)
    local home = space.center(use.to or spec.to)
    local duration = use.duration or spec.duration
    local parts = {}
    parts.approach = approach(spec,{
        target=target,clock=clock,inputs=use.inputs,from=from,to=hit,duration=use.approachDuration or spec.approachDuration,
    })
    if spec.impact then
        parts.contact = spec.impact {target=target,clock=clock,inputs=use.inputs,at=hit,duration=spec.contactDuration}
    elseif spec.contactDuration then
        parts.contact = F.delay(spec.contactDuration,clock)
    end
    local timing
    parts.flight,timing = R.bind(spec.flight,{
        target=target,clock=clock,inputs=use.inputs,from=hit,to=home,duration=duration,peak=use.peak or spec.peak,
    })
    if spec.rotation then
        parts.rotation = spec.rotation {
            target=target,clock=timing.clock or clock,inputs=use.inputs,
            duration=timing.duration,turns=use.turns or spec.turns,
        }
    end
    if spec.landing then
        parts.landing = spec.landing {target=target,clock=clock,inputs=use.inputs,at=home}
    end
    return parts
end

local defaults = {
    approach=motion.fall {},flight=motion.arc {},rotation=motion.spin {},
    landing=motion.bounce {},impact=false,
}

function methods:options() return I.merge(read(self)) end
function methods:extend(options) return wrap(I.merge(read(self),options)) end

return I.constructor(defaults,function(options)
    return wrap(I.merge(defaults,options))
end)
