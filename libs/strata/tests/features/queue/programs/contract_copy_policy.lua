-- A declared adapter can replace a retired first operand while cloning
-- cancelled work. Later overrides and published evidence belong to the copy.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local T=S.Timing
local job=S.Symbols.define("Concept","Job",{identity="event"})
local domain=S.Pending.domain(job,{binding="Filed",key="route"})
local profile=T.define{activation=T.Event,execution=T.Queued,interruption=T.Open,ordering=T.Stable}
local function reject(why,fn,...)
    local ok,message=pcall(fn,...)
    C.equal("reject copy declaration",ok,false)
    assert(message:find(why,1,true),message)
end
reject("invalid cancelled copy policy",T.copies,"Bad",{domain=domain.contract,allowCancelled="yes"})
local probe=T.copies("Check",{domain=domain.contract})
for _,key in ipairs({"1",1.5,2147483648}) do reject("invalid copy key",probe.add,probe,key,"Ship",profile) end
reject("unknown copy field",probe.add,probe,1,"Ship",profile,{amount=3})
local function setup()
    local copies=T.copies("Duplicate",{
        domain=domain.contract,controller=a.actor(),owner=a.ref(1),allowCancelled=true,
        params="who:ref amount:int",receipt="Cloned",from="Origin",created={a.emit("Created")},
    })
    copies:add(1,"Ship",profile,{
        override={{"who",a.arg("who")},{"amount",a.arg("amount")}},
        committed=function(work) return {a.emit("Filed",work,1)} end,
    })
    local work=a.arg("work")
    copies:add(2,"Wait",profile)
    local game=S.compose({entities={{id=1},{id=2},{id=3},{id=4}},definitions={
        D.fact("Filed","work:event route:int"),D.fact("Created",""),
        D.procedure("Wait","",{}),
        D.procedure("Ship","who:ref amount:int",{a.emit("Delivery",a.arg("who"),a.arg("amount"))}),
        D.fact("Delivery","who:ref amount:int"),
        D.command("Queue","",{
            a.let("job",a.enqueue(a.actor(),"Ship",a.ref(3),7)),
            a.emit("Filed",a.var("job"),1),
        },"event",a.var("job")),
        D.command("Remove","work:event",{a.cancel_at(work),a.retire(a.ref(3))}),
        D.command("Next","",{a.resolve()}),
        D.command("Copy","work:event who:ref amount:int fail:bool",{
            copies:invoke(work,false,a.arg("who"),a.arg("amount")),
            a.guard(a.negate(a.arg("fail")),"late failure"),
        }),
    }},copies.book,domain.contract:build())
    return require("lua.strata").open(arg[1],game)
end

for _,cancelled in ipairs({false,true}) do
    local s=setup()
    local original=assert(s:submit(1,"Queue",{}))
    if cancelled then C.command(s,1,"Remove",{original}) end
    s=C.recover(s)
    C.command(s,2,"Copy",{original,4,12,true},"late failure")
    C.equal("rolled back creation",#s:events("Created"),0)
    C.command(s,2,"Copy",{original,4,12,false})
    local record,event=C.only(s,"Cloned")
    local _,created=C.only(s,"Created")
    C.equal("creation before receipt",s:position(created)<s:position(event),true)
    C.equal("original receipt",record.original,original)
    C.equal("independent owner",record.owner,1)
    C.equal("new authority",record.controller,2)
    C.equal("recorded origin",s:query(1,"Origin",{record.copy}),original)
    if cancelled then C.equal("archived input",pcall(s.work,s,original),false)
    else C.list("original operands",s:work(original).args,{3,7}) end
    C.list("override operands",s:work(record.copy).args,{4,12})
    s=C.recover(s)
    C.command(s,2,"Next",{})
    local result=C.only(s,"Delivery")
    C.equal("resolved recipient",result.who,4)
    C.equal("resolved amount",result.amount,12)
    C.equal("original disposition",s:work_state(original).status,cancelled and "cancelled" or "pending")
    C.recover(s)
end
