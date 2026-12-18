-- Supply opt-in resolution and victory conventions over existing match services.
-- The game chooses the participants, clock, command authority and effects.
local a=require("lua.author")
local D=require("lua.standard.definition")
local Pending=require("lua.standard.pending")
local Priority=require("lua.standard.priority")
local resolution=require("lua.standard.resolution.decision")
local victory=require("lua.standard.match.victory")
local M={lastStanding=victory.lastStanding,scoreVictory=victory.scoreVictory}
M.deal=require("lua.standard.membership.deal")

function M.stack(name,spec)
    local cycle,policy={},{}
    for k,v in pairs(spec) do cycle[k]=v end
    for k,v in pairs(spec.resolution or {}) do policy[k]=v end
    assert(not policy.tiers,"use a ranked priority policy for tiers")
    policy.order=policy.order or "newest"
    policy.mode=policy.mode or "one"
    cycle.resolution=policy
    local view=Pending.define(name,{order=policy.order,public=spec.public})
    view.records.Pending[name].priority=name
    view.records.Pending[name].hold="stack"
    local stack=D.compose(view,Priority.define(name,cycle))
    Pending.bind(stack,name)
    function stack.declare(procedure,...)
        return a.when(true,{
            a.guard(stack.canDeclare(),spec.reason or "no priority"),
            a.queue(a.actor(),procedure,...),stack.respond(),
        })
    end
    return stack
end

function M.queue(name,spec)
    spec=spec or {}
    local limit=spec.limit or 65536
    assert(type(limit)=="number" and limit%1==0 and limit>0 and limit<=65536,"invalid drain limit")
    local plan={order=spec.order or "oldest",cancelWhen=spec.cancelWhen,started=spec.started}
    local view=Pending.define(name,{order=plan.order,public=spec.public})
    local r=view.records.Pending[name]
    r.hold="queue"
    r.resolve,r.drain=name..".resolve",name..".drain"
    local more=a.invoke(r.busy)
    local step=a.invoke(r.resolve)
    local queue=D.compose(view,resolution(r.resolve,plan),{definitions={
        D.procedure(r.drain,"",{a.when(more,{a.stabilize(limit,{step},more)})}),
    }})
    return Pending.bind(queue,name)
end

return require("lua.authoring.arguments").exports("S.Prefabs.",M)
