-- Give pure motion samplers a common public clip binding. Only the
-- Forma player advances time. Previews and per-use overrides are detached.
local F = require("forma")
local space = require("forma.prefabs.spatial")
local Adjustments = require("forma.prefabs.motion.adjustments")
local R = {}
-- Recognize only registered motion families through their own public handles.
-- A passive attachment with coincidentally similar methods must stay inert.
local families = {}
function R.family(name,methods,invoke)
    local wrap,read = F.record(name,methods,invoke)
    families[name] = read
    return wrap,read
end

function R.kind(value)
    if type(value)~="table" then return end
    for name,read in pairs(families) do
        if read(value) then return name end
    end
end

local methods = {}
local wrap,read = R.family("Motion recipe",methods,function(self,use)
    return self:clip(use) {target=use.target}
end)

local inputs = require("forma.prefabs.inputs")
local ease = require("forma.prefabs.motion.ease")
local merge = inputs.merge

function R.define(defaults,bind,fields)
    defaults = merge({speed=1,ease=ease.linear,loop=false},defaults)
    fields = merge({duration={min=0,unit="s"},speed={min=0,exclusiveMin=true,unit="x"}},fields)
    return inputs.constructor(defaults,function(options)
        return wrap {defaults=defaults,options=merge({},options),bind=bind,fields=fields}
    end)
end

function methods:extend(options)
    local spec = read(self)
    return wrap {defaults=spec.defaults,options=merge(spec.options,options),bind=spec.bind,fields=spec.fields}
end

function methods:adjustments()
    return Adjustments.describe(read(self))
end

function methods:adjust(patch)
    Adjustments.validate(read(self),patch)
    return self:extend(patch)
end

function methods:options()
    local spec = read(self)
    return merge(spec.defaults,spec.options)
end

local function resolve(self,use)
    local def = read(self)
    local settings = self:options()
    for key,value in pairs(use) do
        if key~="options" and def.options[key]==nil then settings[key] = value end
    end
    for key,value in pairs(use.options or {}) do settings[key] = value end
    for key,value in pairs(settings) do settings[key] = inputs.resolve(value,use) end
    -- These tables are consulted on every sample, even after binding.
    if settings.pivot then settings.pivot = merge(settings.pivot) end
    if settings.channels then settings.channels = merge(settings.channels) end
    Adjustments.checkValues(def.fields,settings)
    return settings
end

local function sampler(self,use,spec)
    local sample = read(self).bind(spec,use)
    return function(t)
        local p = sample(spec.ease and spec.ease(t) or t)
        if spec.map then p = spec.map(p,t) or p end
        if not spec.channels then return p end
        local result = {}
        for key,value in pairs(p) do
            local name = spec.channels[key] or key
            assert(result[name]==nil,"duplicate motion channel "..name)
            result[name] = value
        end
        return result
    end
end

local function clip(self,use)
    use = use or {}
    local spec = resolve(self,use)
    local duration,marks = inputs.timing(spec)
    return F.clip {
        duration=duration,clock=spec.clock,marks=marks,loop=spec.loop,
        sample=sampler(self,use,spec),
    },{duration=duration,clock=spec.clock,ease=spec.ease}
end

function methods:clip(use)
    return (clip(self,use))
end

function R.bind(child,use)
    if not read(child) then
        local plan,timing = child(use)
        return plan,timing or use
    end
    local definition,spec = clip(child,use)
    return definition {target=use.target},spec
end

function methods:preview(t,use)
    return self:clip(use):preview(t)
end

-- Simultaneous samples share a normalized timeline. Their default algebra
-- is deliberately limited to relative displacement, rotation and scale.
local function overlay(result,p)
    for k,v in pairs(p) do
        if result[k]==nil then
            result[k] = v
        elseif k=="scale" or k=="scaleX" or k=="scaleY" then
            result[k] = result[k]*v
        elseif k=="offset_x" or k=="offset_y" or k=="angle" or k=="shear" then
            result[k] = result[k]+v
        elseif k~="pivotX" and k~="pivotY" or v~=result[k] then
            error("choose a combine function for overlapping "..k)
        end
    end
end

-- Children share the resolved placement and named inputs. Timing,
-- remapping and sample callbacks belong to the level declaring them.
R.mix = R.define({duration=.4},function(s)
    local clips = {}
    local context = {target=s.target,inputs=s.inputs,from=s.from,to=s.to,
        at=s.at,around=s.around,control=s.control,velocity=s.velocity,
        direction=s.direction,dx=s.dx,dy=s.dy,pivot=s.pivot,peak=s.peak,normal=s.normal}
    for i,child in ipairs(s) do clips[i] = child:clip(context) end
    assert(#clips>0,"expected motion recipes")
    return function(t)
        local out = {}
        for i,clip in ipairs(clips) do
            local sample = clip:preview(t)
            if s.combine then s.combine(out,sample,i,t) else overlay(out,sample) end
        end
        return out
    end
end)

function R.origin(s)
    if s.from then return space.center(s.from) end
    return space.point(s.target:presented("x"),s.target:presented("y"))
end

function R.segment(s)
    return R.origin(s),space.center(assert(s.to,"expected destination"))
end

function R.lerp(a,b,t)
    return a+(b-a)*t
end

function R.position(a,b,t)
    return {x=R.lerp(a.x,b.x,t),y=R.lerp(a.y,b.y,t)}
end

R.smooth = ease.smooth

function R.direction(s)
    local x,y = s.dx,s.dy
    if x==nil and y==nil and s.direction then x,y = s.direction.x,s.direction.y end
    if x==nil and y==nil then return 1,0 end
    x,y = x or 0,y or 0
    local length = math.sqrt(x*x+y*y)
    assert(length>0,"expected nonzero direction")
    return x/length,y/length
end

return R
