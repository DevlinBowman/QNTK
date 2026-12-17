-- Retain the reason each queue identity left play. A copy has its own history,
-- and a decision in an after rule still belongs to the resolving occurrence.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local engine=require("lua.strata")
local root=a.ref(1)
local work=a.arg("work")
local function action(name,step) return D.command(name,"work:event",{step}) end
local defs={
    D.command("Push","mode:int",{},"event",a.enqueue(root,"Run",a.arg("mode"))),
    D.command("Copy","work:event",{},"event",a.copy_at(work)),
    D.command("Link","",{a.link(root)}),
    D.command("Leave","",{a.withdraw(root)}),
    D.fact("End",""),
    D.command("EndNow","",{a.emit("End")}),
    D.interrupt("Pause","",{a.discard(a.prompt("interrupt",root,0,1))}),
    D.command("Abort","work:event",{a.resolve_at(work),a.guard(false,"rollback")}),
    action("Next",a.resolve_at(work)),action("Cancel",a.cancel_at(work)),action("Expire",a.expire_at(work)),
    D.command("Direct","",{},"event",a.enqueue(root,"Effect",false)),
    D.ability("Effect","ok:bool",{a.require_available(a.arg("ok"),"effect unavailable")}),
    D.fact("Failed",""),
    D.query("Position","work:event","int",a.work_position(work)),
    D.query("Completion","work:event","event",a.work_end(work)),
    D.procedure("Run","mode:int",S.Timing.resolve{
        requires={a.lt(0,a.arg("mode"))},effect="Effect",
        apply={a.invoke("Effect",a.lt(1,a.arg("mode")))},invalid={},failed={a.emit("Failed")},
    }),
}
local rules={
    S.Settlement.terminal{name="Cleanup",event="End"},
    D.rule("after","Ask","Run",{a.when(a.eq(a.arg("mode"),3),{
        a.guard(a.eq(a.prompt("confirm",root,0,1),1),"retry"),
    })}),
}
local statuses={"pending","resolved","withdrawn","cancelled","failed","invalidated","suspended","expired","terminated"}
for _,status in ipairs(statuses) do
    defs[#defs+1]=D.query(status,"work:event","bool",a.work_is(work,status))
end
local s=engine.open(arg[1],{definitions=defs,rules=rules,entities={{id=1}}})
local function position(id) return s:query(1,"Position",{id}) end
local function state(id,expected)
    local info=s:work_state(id)
    assert(info.status==expected,info.status)
    assert(s:query(1,expected,{id})==1 and s:query(1,"Completion",{id})==info.completion)
    if info.completion~=0 then
        local row=s:entry(s:position(info.completion))
        assert(row.reference==s:position(id))
        if row.kind=="settled" then assert(row.member==expected) end
    end
    return info
end
local source=assert(s:submit(1,"Push",{2}))
assert(s:submit(1,"Link",{}))
local copy=assert(s:submit(1,"Copy",{source}))
assert(s:submit(1,"Leave",{}))
state(copy,"withdrawn")
assert(position(copy)==2 and position(source)==1)
state(source,"pending")
local before=s:save()
assert(not s:submit(1,"Abort",{source}) and s:save()==before)
assert(state(source,"pending").completion==0)
assert(s:submit(1,"Next",{source}))
state(source,"resolved")
for command,expected in pairs({Cancel="cancelled",Expire="expired"}) do
    local id=assert(s:submit(1,"Push",{2}))
    assert(s:submit(1,command,{id}))
    state(id,expected)
end
local invalid=assert(s:submit(1,"Push",{0}))
local failed=assert(s:submit(1,"Push",{1}))
local direct=assert(s:submit(1,"Direct",{}))
assert(position(invalid)==1 and position(failed)==2 and position(direct)==3)
local untouched=s:save()
assert(not s:submit(1,"Abort",{failed}) and untouched==s:save())
assert(not s:work_issue(failed))
assert(s:submit(1,"Next",{failed}))
assert(position(failed)==2 and position(direct)==2)
assert(s:submit(1,"Next",{direct}) and s:submit(1,"Next",{invalid}))
assert(position(failed)==2 and position(direct)==2 and position(invalid)==1)
assert(state(failed,"failed").decision~=0 and #s:events("Failed")==1)
assert(state(direct,"failed").decision==0 and state(invalid,"invalidated").decision~=0)
for _,id in ipairs({failed,direct}) do
    local issue=s:work_issue(id)
    assert(issue.reason=="effect unavailable" and issue.kind=="unavailable" and issue.operation=="Effect")
    local trace=s:explain(issue.event)
    assert(trace.work==id and trace.failure.event==issue.event)
    assert(issue.ability==trace.failure.reference and issue.source==trace.failure.source)
    assert(s:work_of(issue.event)==id and not s:work_issue(id,2))
    assert(s:restore(s:save()):work_issue(id).event==issue.event)
end
assert(not s:work_issue(invalid) and not s:work_issue(copy))
local paused=assert(s:submit(1,"Push",{3}))
assert(s:submit(1,"Next",{paused}))
local info=state(paused,"suspended")
assert(info.request~=0 and info.completion==0)
local function checkActive(branch)
    local active=assert(branch:resolving())
    assert(active.work==paused and active.transition==info.transition and active.position==1)
    assert(active.name=="Run" and active.args[1]==3 and active.controller==1)
    assert(active.prompt=="confirm" and not active.selecting)
    assert(not active.request and not active.choices and not active.chooser)
end
checkActive(s)
local nested=s:fork()
assert(nested:submit(1,"Pause",{}))
assert(nested:work_state(paused).status=="suspended" and not nested:resolving())
assert(nested:answer(1,nested:pending(1),1))
assert(nested:work_of(nested:event())==0 and nested:work_of(info.request)==paused)
checkActive(nested)
checkActive(nested:restore(nested:save()))
s=s:restore(s:save())
assert(state(paused,"suspended").request==info.request and position(paused)==1)
local pending=s:save()
assert(not s:answer(1,s:pending(1),0) and pending==s:save())
assert(s:answer(1,s:pending(1),1))
assert(state(paused,"resolved").transition==info.transition and not s:resolving())
local terminal=assert(s:submit(1,"Push",{2}))
assert(s:submit(1,"EndNow",{}))
state(terminal,"terminated")
s=s:replay()
state(terminal,"terminated")
state(failed,"failed")
state(copy,"withdrawn")
assert(position(copy)==2 and position(failed)==2 and position(terminal)==1)
assert(not pcall(position,s:events("End")[1]))
assert(not pcall(s.work_state,s,s:events("End")[1]))
