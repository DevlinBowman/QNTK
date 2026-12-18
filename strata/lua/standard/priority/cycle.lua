-- Rotate through the distinct eligible participants in declared order. A prior
-- pass counts only for the same roster, authority, work, frame and optional boundary.
local a=require("lua.author")
local D=require("lua.standard.definition")
local actor,roster=a.actor(),a.var("roster")
local successor=require("lua.standard.participants.successor")

-- A reaction to the final pass can itself reopen priority. The previous
-- agreement never authorizes different work or a different window.
local function unchanged(p)
    local same=a.eq(a.queue_revision(),a.var("revision"))
    if p.windows then same=a.both(same,a.eq(p.windows.frame,a.var("frame"))) end
    if p.passBoundary then same=a.both(same,a.eq(p.passBoundary,a.var("passBoundary"))) end
    local responded=a.lt(0,a.event_count(p.respond,a.anchor()))
    local refreshed=a.lt(0,a.event_count(p.refresh,a.anchor()))
    return a.both(same,a.negate(a.either(responded,refreshed)))
end

local function pass(p,onComplete)
    local function prior(key) return a.event_arg(p.fact,a.var("prior"),key) end
    local sameTurn=a.both(a.eq(prior("roster"),roster),a.eq(prior("next"),actor))
    local sameWork=a.both(a.eq(prior("revision"),a.var("revision")),a.eq(prior("frame"),a.var("frame")))
    if p.passBoundary then sameWork=a.both(sameWork,a.eq(prior("boundary"),a.var("passBoundary"))) end
    local count,complete,nextSeat=a.var("count"),a.var("complete"),a.var("next")
    return D.command(p.pass,"",{
        a.guard(a.invoke(p.canPass),p.reason),
        a.let("roster",p.roster),a.let("count",1),
        a.let("revision",a.queue_revision()),a.let("top",a.work_at(1)),
        a.let("frame",p.windows and p.windows.frame or a.opening()),
        a.let("passBoundary",p.passBoundary or a.opening()),
        a.when(a.get(p.scope,p.passed),{
            a.let("prior",a.history(p.fact)),
            a.when(a.both(sameTurn,sameWork),{a.assign("count",a.add(prior("count"),1))}),
        }),
        a.let("complete",a.eq(count,a.count(roster))),
        a.let("next",a.invoke(p.successor,actor,roster)),
        a.set(p.scope,p.passed,a.negate(complete)),
        a.set(p.scope,p.holder,nextSeat),
        a.emit(p.fact,actor,nextSeat,roster,count,a.var("top"),a.var("frame"),a.var("revision"),a.var("passBoundary")),
        a.when(complete,{
            a.when(a.both(p.active,unchanged(p)),{
                a.when(p.window,{a.when(a.eq(roster,p.roster),onComplete)}),
            }),
        }),
    })
end

local function reconcile(p)
    local holder=a.get(p.scope,p.holder)
    return D.procedure(p.refresh,"",{
        a.let("roster",p.roster),
        a.guard(a.lt(0,a.count(roster)),"empty priority order"),
        a.when(a.negate(a.contains(roster,holder)),{a.set(p.scope,p.holder,a.nth(roster,1))}),
        a.set(p.scope,p.passed,false),
    })
end

return function(p,onComplete)
    local entitled=a.eq(actor,a.get(p.scope,p.holder))
    local ready=a.both(a.negate(a.waiting()),a.both(p.active,entitled))
    return {
        D.fact(p.fact,"holder:ref next:ref roster:list count:int top:event frame:event revision:event boundary:event"),
        successor(p.successor),reconcile(p),
        D.guarded_query(p.hasPriority,"","bool",ready,a.contains(p.roster,actor),false),
        D.export(D.guarded_query(p.canPass,"","bool",a.invoke(p.hasPriority),p.window,false)),
        pass(p,onComplete),
    }
end
