-- Compile an authored pending-work selector with a game-supplied predicate.
-- The chosen occurrence must still match after a private offer is restored.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local symbols=require("lua.standard.symbols")
local C=require("tests.contracts.check")
local graph=symbols.catalog()
local owner=symbols.define("Action","Review")
graph:declareAll({Review=owner})
local scope=graph:scope(owner)
local jobs=symbols.define("Selector","Jobs",{work=true,params="level:int"})
local select=S.Selection.from(jobs,"assign",{level=2})
C.equal("unused selector",graph:used(jobs),false)
local chosen=scope:lower(select,"pick")
C.equal("linked selector",graph:used(jobs),true)
local items=scope:lower(S.Selection.candidates(jobs,{level=2}),"inspect")
local batch=S.Selection.from(jobs,"dispatch",{level=2,mode="all"})
local all=scope:lower(batch,"dispatch")
local function matches(selector,item,chooser,args)
    C.equal("selector identity",selector,jobs)
    return a.both(a.eq(a.owner_at(item),chooser),
        a.eq(a.pending_at(item,"Job","level"),args.level))
end
local function onWork(cause,item) return {a.emit("Approved",cause,item)} end
local policy={order="oldest",chooser=a.ref(2),matches=matches,onWork=onWork}
local game=graph:compile({entities={{id=1},{id=2}},definitions={
    D.query("Eligible","","event_list",items),
    D.procedure("Job","level:int",{}),
    D.command("Queue","level:int",{},"event",a.enqueue(a.actor(),"Job",a.arg("level"))),
    D.command("Check","",{},"event",a.enqueue(a.actor(),"Review")),
    D.command("Dispatch","",{},"event",a.enqueue(a.actor(),"Batch")),
    D.procedure("Batch","",{
        a.let("jobs",all),
        a.each(a.var("jobs"),"job",{a.emit("Handled",a.var("job"))}),
    }),
    D.fact("Handled","job:event"),
    D.command("Next","",{a.resolve()}),
    D.procedure("Review","",{a.discard(chosen)}),
    D.fact("Approved","cause:event selected:event"),
    D.interrupt("Transfer","item:event",{a.handoff_at(a.arg("item"),a.ref(1))}),
}},policy)
local s=require("lua.strata").open(arg[1],game)
C.list("selection catalog",s:record_keys("Selection"),{select.name,batch.name})
C.list("absent records",s:record_keys("Absent"),{})
-- An empty set is a recorded decision. A read cannot make that
-- decision or authorize later work, even if the same items still match.
local function dispatch(session,expected)
    local fork=session:fork()
    local record=fork:record("Selection",batch.name)
    local cause=assert(fork:submit(1,"Dispatch",{}))
    assert(fork:submit(1,"Next",{}))
    fork=C.recover(fork)
    assert(not fork:pending(2))
    local receipt,id=C.only(fork,record.receipt)
    C.equal("set lookup",fork:query(1,record.latest,{cause}),id)
    C.equal("selected count",receipt.count,#expected)
    local members=fork:events(record.member)
    local approved,handled=fork:events("Approved"),fork:events("Handled")
    assert(#approved==#expected and #handled==#expected and #members==#expected)
    for i,item in ipairs(expected) do
        local member=fork:inputsAt(members[i],record.member)
        local grant=fork:inputsAt(approved[i],"Approved")
        assert(member.selection==id and member.selected==item)
        assert(grant.cause==cause and grant.selected==item)
        C.equal("ordered execution",fork:inputsAt(handled[i],"Handled").job,item)
    end
end
dispatch(s,{})
assert(s:submit(1,"Queue",{2}))
local first=assert(s:submit(2,"Queue",{2}))
assert(s:submit(2,"Queue",{1}))
local last=assert(s:submit(2,"Queue",{2}))
local baseline=s:save()
C.list("eligible before prompt",s:query_items(2,"Eligible",{}),{first,last})
C.unchanged("read before prompt",s,baseline)
assert(#s:events("Approved")==0)
dispatch(s,{first,last})
local review=assert(s:submit(1,"Check",{}))
assert(s:submit(1,"Next",{}))
s=C.recover(s)
C.equal("selector privacy",s:pending(1),nil)
local q=assert(s:pending(2))
C.list("linked pending candidates",q.choices,{first,last})
local changed=s:fork()
assert(changed:submit(1,"Transfer",{last}))
changed=C.recover(changed)
C.list("current work after handoff",changed:query_items(2,"Eligible",{}),{first})
local answer=changed:pending(2)
local before=changed:save()
local ok,why=changed:answer(2,answer,last)
C.equal("selection rechecked",ok,nil)
C.equal("selection rejection",why,"selection invalidated")
C.unchanged("invalid selection",changed,before)
assert(s:answer(2,q,last))
local receipt=C.only(s,"Approved")
C.equal("review cause",receipt.cause,review)
C.equal("selected work",receipt.selected,last)
C.recover(s)

-- Only an internal procedure or a query may produce this collection.
local function invalid(def)
    local ok,why=pcall(require("lua.strata").open,arg[1],{entities={{id=1}},definitions={def}})
    assert(not ok and tostring(why):match("unknown type event_list"),tostring(why))
end
invalid(D.command("Forge","jobs:event_list",{}))
invalid(D.command("Expose","",{},"event_list",a.work_items()))
