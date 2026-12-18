-- A workshop shares a shift across two stages. Its usage and outstanding
-- reservation must both expire when another visit starts at the same desk.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local engine=require("lua.strata")
local board=a.ref(3)
local time=S.Time.clock{name="Day",subject=board,field="stage",sequence=true,stages={
    {name="off"},
    {scope="shift",stages={
        {name="desk",from={"off","shift"},restart="shift"},
        {name="floor"},
    }},
    {name="closed",from={"shift"}},
}}
local beat=time.beat("shift")
local jobs=S.Allowance.define("Jobs",{beat=beat,limit=3})
local bonus=S.Once.define("Bonus",{beat=beat})
assert(not pcall(S.Allowance.define,"Missing",{limit=2}))
assert(not pcall(S.Allowance.define,"Double",{limit=2,manual=true,beat=beat}))
assert(not pcall(S.Allowance.define,"Empty",{limit=0,beat=beat}))
local actor,n=a.actor(),a.arg("amount")
local function enter(stage) return a.invoke("Day.enter."..stage) end
local s=engine.open(arg[1],S.compose({
    entities={{id=1},{id=2},{id=3}},
    definitions={
        D.command("Start","",{enter("desk")}),
        D.command("Continue","",{enter("floor")}),
        D.command("Close","",{enter("closed")}),
        D.query("Exhausted","","bool",jobs.exhausted(actor)),
        D.command("Work","amount:int",{jobs.use(actor,n,{a.emit("Done",n)})}),
        D.command("Overrun","",{jobs.use(actor,1,{enter("desk")})}),
        D.command("Reserve","",{},"event",a.invoke("Bonus.reserve",actor,a.anchor(),a.anchor())),
        D.command("Claim","token:event",{a.invoke("Bonus.consume",actor,a.arg("token"))}),
        D.fact("Done","amount:int"),
    },
},time,jobs,bonus))
local function remaining(seat) return s:query(seat,"Jobs.available",{seat}) end
assert(remaining(1)==0 and s:query(1,"Bonus.available",{1})==0 and not s:submit(1,"Reserve",{}))
assert(s:submit(1,"Start",{}))
local visit=s:query(1,beat.query,{})
assert(s:record("Allowance","Jobs").beat==beat.query)
assert(s:submit(1,"Work",{2}) and remaining(1)==1 and remaining(2)==3)
local ticket=assert(s:submit(1,"Reserve",{}))
assert(s:submit(1,"Continue",{}) and remaining(1)==1)
s=s:restore(s:save())
local before=s:save()
assert(not s:submit(1,"Overrun",{}) and s:save()==before)
for _,amount in ipairs({0,-1,2}) do assert(not s:submit(1,"Work",{amount}) and s:save()==before) end
assert(s:submit(1,"Work",{1}) and remaining(1)==0 and #s:events("Done")==2)
assert(s:query(1,"Exhausted",{})==1 and s:query(2,"Exhausted",{})==0)
local receipt=s:inputs(s:entry(s:position(s:events("Jobs.consumed")[2])))
assert(receipt.used==3 and receipt.amount==1 and receipt.boundary==visit)
assert(s:submit(1,"Start",{}) and s:query(1,beat.query,{})~=visit and remaining(1)==3)
assert(not s:submit(1,"Claim",{ticket}) and s:query(1,"Bonus.available",{1})==1)
assert(s:submit(1,"Work",{1}) and remaining(1)==2)
assert(s:submit(1,"Close",{}) and remaining(1)==0 and s:query(1,"Bonus.available",{1})==0)
assert(not s:submit(1,"Work",{1}) and s:save()==s:replay():save())

-- Explicit renewals also identify a visit, even when both visible counts are zero.
local credit=S.Allowance.define("Credit",{manual=true,limit=2,visibility="*"})
local Pass=S.Payment.Cost("Pass",{resource=credit})
local offers=S.Payment.offers{pass=Pass}
local entities={{id=1},{id=2}}
local steps={a.when(offers.MayPay("fare",actor,actor,{Pass(2)}),{a.emit("PaidFare")})}
local fare=engine.open(arg[1],S.compose({
    entities=entities,definitions={
        D.command("Open","",{credit.renew(actor)}),
        D.interrupt("Renew","",{credit.renew(a.ref(1))}),
        D.fact("PaidFare",""),D.command("Ask","",steps),
    },
},credit,S.Payment.library{Pass},offers.library(steps,entities)))
assert(fare:query(1,"Credit.available",{1})==0)
assert(fare:submit(1,"Open",{}) and fare:submit(1,"Ask",{}))
local paid=fare:fork()
assert(paid:answer(1,paid:pending(1),1) and paid:project(2,1,credit.field)==2)
assert(paid:submit(1,"Open",{}) and paid:project(2,1,credit.field)==0)
assert(fare:submit(2,"Renew",{}))
fare=fare:restore(fare:save())
local saved=fare:save()
assert(not fare:answer(1,fare:pending(1),1) and fare:save()==saved)
assert(fare:decline(1,fare:pending(1)) and fare:query(1,"Credit.available",{1})==2)
assert(#paid:events("PaidFare")==1 and #fare:events("PaidFare")==0)
assert(fare:save()==fare:replay():save())
