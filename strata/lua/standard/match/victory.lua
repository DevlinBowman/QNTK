-- Offer familiar end conditions over the same roster decision. With multiple
-- simultaneous qualifiers or no survivors the match awaits adjudication.
local a=require("lua.author")
local result=require("lua.standard.match.result")
local sequence=require("lua.sequence")
local quantity=require("lua.standard.state.quantity")
local M={}

local function policy(name,spec,kind,qualifies,decide)
    local options={policy=kind,players=spec.players,field=spec.field,visibility=spec.visibility,
        cleanup=spec.cleanup,abort=spec.abort,event=spec.event,checks={}}
    assert(not (spec.checks and spec.on),"choose named checks or one event")
    local checks=spec.checks or {{name=name..".check",on=spec.on}}
    for i,check in ipairs(sequence(checks,"victory checks")) do
        options.checks[i]={name=check.name,on=check.on,qualifies=qualifies(check),decide=decide}
    end
    return result.define(name,options)
end

local function predicate(value)
    if type(value)=="table" and value.records and value.records.Condition then
        return assert(value.test,"expected a single condition")
    end
    return value
end

function M.lastStanding(name,spec)
    local eliminated=predicate(assert(spec.eliminated,"missing elimination condition"))
    local function survivors(check)
        local also=predicate(check.also)
        return function(player)
            local out=eliminated(player)
            if also then out=a.either(out,also(player)) end
            return a.negate(out)
        end
    end
    return policy(name,spec,"lastStanding",survivors,function(group) return a.lt(a.count(group),2) end)
end

function M.scoreVictory(name,spec)
    local score=quantity.field((assert(spec.score,"missing score field")))
    local threshold=assert(spec.threshold,"missing victory threshold")
    local function qualifies(check)
        assert(not check.also,"additional losses require elimination")
        return function(player) return a.negate(a.lt(a.get(player,score),threshold)) end
    end
    return policy(name,spec,"scoreVictory",qualifies,function(group) return a.lt(0,a.count(group)) end)
end
return M
