-- Assemble a leap out of independently replaceable windup, airborne
-- and landing motions. Omit either grounded phase explicitly with false.
local F = require("forma")
local R = require("forma.prefabs.motion.recipe")
local I = require("forma.prefabs.inputs")
local elastic = require("forma.prefabs.motion.effects.elastic")
local path = require("forma.prefabs.motion.paths.trajectories")
local action = require("forma.prefabs.motion.effects.momentum")
local defaults = {
    anticipation=action.anticipation {duration=.13,direction={x=0,y=-1},distance=5},
    flight=path.arc {duration=.46,height=80},
    landing=elastic.squash {duration=.14,pivot={u=.5,v=1}},
}
local methods = {}
local function sequence(self,use)
    local parts = self:parts(use)
    local list = {}
    if parts.anticipation then list[#list+1] = parts.anticipation end
    list[#list+1] = parts.flight
    if parts.landing then list[#list+1] = parts.landing end
    return F.sequence(list)
end
local wrap,read = R.family("Leap",methods,sequence)
function methods:parts(use)
    local spec = read(self)
    local from,to = use.from or spec.from,use.to or spec.to
    local result = {}
    for _,name in ipairs({"anticipation","flight","landing"}) do
        if spec[name] then
            result[name] = spec[name] {
                target=use.target,from=from,to=to,at=name=="landing" and to or from,
                clock=use.clock or spec.clock,inputs=use.inputs,
            }
        end
    end
    return result
end
function methods:options() return I.merge(read(self)) end
function methods:extend(options) return wrap(I.merge(read(self),options)) end
return I.constructor(defaults,function(options) return wrap(I.merge(defaults,options)) end)
