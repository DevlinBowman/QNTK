-- An event-only copy either inherits a confirmed occurrence or clears it
-- before asking again. A stale choice never earns a selection receipt.
local S=require("lua.standard")
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local define,T=S.Symbols.define,S.Timing
local job=define("Concept","Package",{identity="event"})
local jobs=S.Pending.domain(job)
local reviews=S.Pending.domain(define("Concept","Review",{identity="event"}),{binding="Filed",key="route"})
local plan=S.Targets.define{targets={S.Targets.bind("item",jobs:selector("PackageChoice"))}}
local profile=T.define{activation=T.Event,execution=T.Queued,interruption=T.Open,ordering=T.Stable}
local copies=T.copies("Duplicate",{controller=a.actor(),domain=reviews.contract,policy="fizzle"})
copies:add(1,"Inspect",profile,{plan=plan})
local _,_,params=plan:resolution()
local work=a.var("work")
local defs={
    D.query("Available","","bool",plan:available{controller=a.actor()}),
    D.command("Pack","",{
        a.let("work",a.enqueue(a.actor(),"Deliver")),jobs.contract(work),
    },"event",work),
    D.procedure("Deliver","",{}),
    D.procedure("Inspect",params,{}),
    D.fact("Filed","work:event route:int"),
    D.command("Review","item:event",{
        a.let("work",a.enqueue(a.actor(),"Inspect",a.empty(),a.arg("item"))),
        a.emit("Filed",work,1),
        unpack(plan:selections(work,"Inspect")),
    },"event",work),
    D.command("Copy","work:event again:bool",{copies:invoke(a.arg("work"),a.arg("again"))}),
    D.interrupt("Remove","work:event",{a.cancel_at(a.arg("work"))}),
}
local game=S.compose({entities={{id=1},{id=2}},definitions=defs},
    jobs.contract:build(),reviews.contract:build(),copies.book)
local base=require("lua.strata").open(arg[1],game)
C.equal("empty event pool",base:query(1,"Available",{}),0)
local first=assert(base:submit(1,"Pack",{}))
C.equal("unbound review",S.Pending.binding(base,1,reviews.contract,first),nil)
local second=assert(base:submit(2,"Pack",{}))
C.equal("event available",base:query(1,"Available",{}),1)
local original=assert(base:submit(1,"Review",{first}))
local function chosen(s,work,item)
    C.equal("pending event slot",s:work(work).args[2],item)
    for _,id in ipairs({first,second}) do
        C.equal("selection authority",s:query(1,jobs.selected.name,{work,id}),item==id and 1 or 0)
    end
end
chosen(base,original,first)
local keep=base:fork()
C.command(keep,2,"Copy",{original,0})
chosen(C.recover(keep),C.only(keep,"ReviewCopied").copy,first)
C.equal("inherited without prompt",keep:pending(2),nil)
assert(base:submit(2,"Copy",{original,1}))
base=C.recover(base)
local offer=base:pending(2)
C.equal("private selection",base:pending(1),nil)
C.list("newest first",offer.choices,{second,first})
chosen(base,offer.work,0)
for _,cancel in ipairs({false,true}) do
    local s=base:fork()
    if cancel then C.command(s,1,"Remove",{second}) end
    s=C.recover(s)
    local before=s:save()
    assert(not s:answer(1,s:pending(2),second))
    C.unchanged("copy chooser",s,before)
    assert(s:answer(2,s:pending(2),second))
    chosen(s,original,first)
    if cancel then
        C.equal("stale copy",s:work_state(offer.work).status,"cancelled")
        C.equal("no false receipt",s:query(1,jobs.selected.name,{offer.work,second}),0)
    else chosen(s,offer.work,second) end
    C.recover(s)
end
