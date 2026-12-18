-- Observe a copy while a sibling resolves and suspends. Rejected edits
-- must restore both live queue order and every historical index.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local work=a.arg("work")
local defs={
    D.query("Revision","","event",a.queue_revision()),
    D.query("Removed","","event",a.queue_removal()),
    D.query("Position","work:event","int",a.work_position(work)),
    D.command("Push","",{},"event",a.enqueue(a.actor(),"Review")),
    D.command("Broken","",{},"event",a.enqueue(a.actor(),"Double")),
    D.command("Copy","work:event",{},"event",a.copy_at(work)),
    D.procedure("Helper","",{a.disposition("invalidated")}),
    D.procedure("Review","",{
        a.invoke("Helper"),
        a.let("answer",a.prompt("review",a.controller(),0,1)),
        a.when(a.eq(a.var("answer"),0),{a.disposition("failed")}),
    }),
    D.procedure("Double","",{a.disposition("invalidated"),a.disposition("failed")}),
    D.command("Run","work:event",{a.resolve_at(work)}),
    D.interrupt("Respond","work:event",{a.resolve_at(work)}),
    D.command("Reject","work:event",{
        a.handoff_at(work,a.ref(2)),a.handoff_at(work,a.ref(1)),
        a.discard(a.copy_at(work)),a.cancel_at(work),a.guard(false,"late"),
    }),
}
local base=require("lua.strata").open(arg[1],{entities={{id=1},{id=2}},definitions=defs})
local function edit(s) return s:query(1,"Revision",{}) end
local function removed(s) return s:query(1,"Removed",{}) end
local original=assert(base:submit(1,"Push",{}))
local copy=assert(base:submit(1,"Copy",{original}))
local function unchanged(s)
    C.equal("copy revised queue",edit(s),copy)
    C.equal("no removal",removed(s),0)
    C.equal("no handoff",s:work_control(original).count,0)
    C.equal("first position",s:query(1,"Position",{original}),1)
    C.equal("second position",s:query(1,"Position",{copy}),2)
end
unchanged(base)
C.command(base,1,"Reject",{original},"late")
unchanged(base)
unchanged(C.recover(base))

local function double()
    local s=base:fork()
    local broken=assert(s:submit(1,"Broken",{}))
    local saved=s:save()
    for attempt=1,2 do
        local ok,why=s:submit(1,"Run",{broken})
        C.equal("duplicate outcome",ok,nil)
        C.equal("duplicate reason",why,"duplicate work transition")
        C.unchanged("duplicate rollback",s,saved)
        C.equal("decision cleared",s:work_state(broken).decision,0)
        C.equal("no phantom edit",edit(s),broken)
        C.equal("no phantom removal",removed(s),0)
    end
    C.recover(s)
end
double()
assert(base:submit(1,"Run",{original}))
local outer=base:pending(1).id
C.equal("shifted pending",base:query(1,"Position",{copy}),1)
C.equal("frozen departure",base:query(1,"Position",{original}),1)
assert(base:submit(2,"Respond",{copy}))
base=C.recover(base)
local inner=base:pending(1).id
C.equal("independent requests",outer~=inner,true)
C.equal("outer work",base:work_state(original).request,base:event(outer))
C.equal("inner work",base:work_state(copy).request,base:event(inner))
C.equal("latest removal",removed(base),base:work_state(copy).transition)
local function complete(s,id,n)
    assert(s:answer(1,s:pending(1),n))
    local info=s:work_state(id)
    C.equal("direct disposition",info.status,n==0 and "failed" or "resolved")
    C.equal("decision recorded",info.decision~=0,n==0)
    C.equal("completion owner",s:work_of(info.completion),id)
end
for x=0,1 do
    for y=0,1 do
        local s=base:fork()
        complete(s,copy,x)
        s=C.recover(s)
        C.equal("outer resumes",s:pending(1).id,outer)
        complete(s,original,y)
        C.equal("settled queue",s:pending(1),nil)
        C.recover(s)
    end
end
