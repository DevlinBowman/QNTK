-- The game decides whose earnings qualify, which ally may take the balance
-- and who chooses fresh targets. Strata owns reservations and allocation.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local one,two,ally=a.ref(1),a.ref(2),a.ref(3)
local receipt,source=a.arg("receipt"),a.arg("source")
local zero=a.opening()

local function eligibility(units,order)
    local within=a.eq(a.event_arg("Gift",source,"round"),a.history("Round",2))
    local mine=a.eq(a.event_arg("Gift",source,"controller"),a.id(one))
    return {
        D.guarded_query("Qualifies","source:event","bool",a.is_event("Gift",source),
            a.both(within,mine),false),
        units.select("EligibleLine",{order=order,where=function(origin)
            return a.invoke("Qualifies",origin)
        end}),
    }
end

local function listener(name)
    local line,token=a.var("line"),a.var("token")
    local ready=a.both(a.eq(a.arg("payer"),a.id(two)),a.lt(a.arg("paid"),a.arg("amount")))
    local first=a.eq(a.count_by("Support.reserved","claim",receipt),0)
    local available=a.both(first,a.invoke("Support.available",one))
    local canOffer=a.invoke("Cost.transfer.allowed",receipt,ally)
    local consent=a.eq(a.prompt("support",one,0,1),1)
    local valid=a.invoke("Cost.transfer.allowed",receipt,ally)
    return D.rule("after",name,"Cost.opened",{
        a.when(a.both(ready,available),{
            a.let("line",a.invoke("EligibleLine",a.arg("debit"))),
            a.when(a.both(a.negate(a.eq(line,zero)),canOffer),{
                a.let("token",a.invoke("Support.reserve",one,receipt,line)),
                a.let("consent",consent),
                a.when(a.invoke("Support.pending",one,token),{
                    a.let("accept",a.both(a.var("consent"),valid)),
                    a.when(a.var("accept"),{
                        a.invoke("Cost.transfer",receipt,ally),
                        a.invoke("Support.consume",one,token),
                    }),
                    a.when(a.negate(a.var("accept")),{a.invoke("Support.cancel",one,token)}),
                }),
            }),
        }),
    })
end

local function copy()
    local win=a.var("win")
    local line=a.event_arg("Support.consumed",win,"source")
    local gift=a.event_arg("Units.spent",line,"source")
    local target=a.choose("newTarget",one,a.list(one,two))
    return D.rule("after","Copy","Cost.released",{
        a.let("win",a.history_by("Support.consumed","claim",receipt)),
        a.when(a.negate(a.eq(win,zero)),{
            a.let("earned",a.work_of(gift)),
            a.times(2,{
                a.let("target",target),
                a.let("copy",a.copy_resolved(a.var("earned"),one,"Reward","target",a.var("target"))),
                a.emit("Copied",receipt,line,a.var("copy")),
            }),
        }),
    })
end

local function fund()
    local function earn(who,n)
        return a.when(true,{a.queue(who,"Reward",two,n),a.resolve()})
    end
    return D.command("Fund","",{
        a.emit("Round"),
        a.discard(a.invoke("Units.credit",two,1,zero)),
        earn(two,1),earn(one,3),earn(one,4),
        a.discard(a.invoke("Units.credit",ally,7,zero)),
        a.emit("Round"),
    })
end

local function commands()
    local amount=a.arg("amount")
    local cost=a.invoke("Cost.open",two,amount,a.arg("paid"))
    return {
        D.fact("Round",""),D.fact("Gift","controller:id round:event amount:int"),
        D.fact("Copied","receipt:event line:event work:event"),
        D.procedure("Reward","target:ref amount:int",{
            a.let("gift",a.publish("Gift",a.id(a.controller()),a.history("Round"),amount)),
            a.discard(a.invoke("Units.credit",a.arg("target"),amount,a.var("gift"))),
        }),
        fund(),D.command("Idle","",{a.set(one,"idle",true)}),
        D.command("Pay","amount:int paid:int",{},"event",cost),
        D.interrupt("Compete","amount:int paid:int",{},"event",cost),
        D.interrupt("Turn","",{a.emit("Round")}),
        D.interrupt("Steal","",{a.set(ally,"controller",two)}),
        D.interrupt("Consume","token:event",{a.invoke("Support.consume",one,a.arg("token"))}),
        D.command("Other","",{},"event",a.invoke("Units.debit",two,1)),
        D.command("Leave","",{a.set(ally,"present",false)}),
        D.command("Edit","receipt:event amount:int",{a.invoke("Cost.adjust",receipt,amount)}),
        D.command("Finish","receipt:event",{},"bool",a.invoke("Cost.settle",receipt)),
        D.command("Reverse","receipt:event",{a.invoke("Units.reverse",receipt)}),
        D.command("Retarget","work:event",{a.retarget_at(a.arg("work"),"Reward","target",two)}),
        D.command("Deliver","",{a.resolve()}),
        D.query("CopyOf","work:event","event",a.copied_from(a.arg("work"))),
    }
end

return function(library,order,preferred)
    local units=S.Allocation("Units",4,{order=order})
    local due=S.Payment.Obligation("Cost",{default=4,allocation=units,
        accept=function(who)
            return a.both(a.get(who,"present"),a.eq(a.get(who,"controller"),one))
        end,
    })
    local opportunity=S.Once.define("Support",{boundary=a.history("Round")})
    local game=D.compose({
        entities={{id=1},{id=2},{id=3,present=true},{id=4}},
        fields={{"present","bool",false},{"controller","ref",1},{"idle","bool",false}},
        definitions=commands(),rules={listener("First"),listener("Competing"),copy()},
    },units,due,opportunity,{definitions=eligibility(units,preferred)})
    local s=require("lua.strata").open(library,game)
    assert(s:submit(1,"Fund",{}))
    return s
end
