-- Exercise the public timing API in a game with no Quali concepts. An immediate
-- request may ask its controller for input without yielding an interrupt window.
local T=require("lua.standard").Timing
local D=require("lua.standard.definition")
local a=require("lua.author")
local S=require("lua.strata")
local source=a.arg("source")
local function profile(execution,interruption)
    return T.define{
        activation=T.Requested,execution=execution,interruption=interruption,
        params="source:ref",allowance={a.eq(source,a.actor()),a.get(source,"ready")},
    }
end
local profiles={Inspect=profile(T.Immediate,T.Exclusive),Allocate=profile(T.Queued,T.Open)}
local function work()
    return {controller=a.actor(),proc="Award",args={a.empty()},link=source,
        slots={{name="recipient",items=function() return a.list(a.ref(2),a.ref(3)) end}},
        represented=function(item) return {a.emit("Represented",item)} end,
        committed={a.emit("Committed")},queued={a.emit("Window")},resolved={a.emit("Finished")},
    }
end
local book=D.compose({
    entities={{id=1,ready=true},{id=2},{id=3}},
    fields={{"ready","bool",false},{"points","int",0}},
    definitions={
        D.fact("Represented","work:event"),D.fact("Committed",""),D.fact("Window",""),D.fact("Finished",""),
        D.query("Protected","","bool",a.protected_choice()),
        D.query("Depth","","int",a.queued()),D.query("Top","","event",a.work_at(1)),
        D.procedure("Award","targets:list",{
            a.set(a.nth(a.arg("targets"),1),"points",a.prompt("points",a.controller(),1,5)),
        }),
        T.request("InspectNow",profiles,"Inspect",work()),
        T.request("Queue",profiles,"Allocate",work()),
        D.command("Next","",{a.resolve()}),
        D.procedure("Replacement","targets:list",{a.emit("Finished")}),
        D.interrupt("Replace","",{a.rewrite("Award","Replacement")}),
        D.command("Scoped","",{
            a.exclusive({a.exclusive({a.discard(a.prompt("inside",a.actor(),1,2))})}),
            a.discard(a.prompt("outside",a.actor(),1,2)),
        }),
        D.interrupt("Withdraw","",{a.cancel()}),
        D.interrupt("TakeOver","",{a.transfer(a.actor())}),
        D.interrupt("Delegate","work:event request:event recipient:ref",T.transfer{
            authority="choice",proc="Award",work=a.arg("work"),request=a.arg("request"),
            recipient=a.arg("recipient"),allowed=a.eq(a.actor(),a.chooser()),
        }),
        D.command("SelectTwice","work:event",{
            a.discard(a.offer("first",a.actor(),a.entities(),a.arg("work"))),
            a.discard(a.offer("second",a.actor(),a.entities(),a.arg("work"))),
        }),
    },
},T.library(profiles))

local function protected(s)
    assert(s:query(1,"Protected",{})==1 and s:query(1,"Timing.Inspect.allowed",{1})==0)
    local before=s:save()
    local proposal=s:probe(2,{{command="TakeOver"}})[1]
    assert(proposal.status=="blocked" and proposal.reason=="exclusive choice")
    local ok,why,verdict=s:submit(2,"TakeOver",{})
    assert(not ok and why==proposal.reason and verdict.status=="blocked")
    assert(before==s:save() and s:pending(1) and not s:pending(2))
end

local function immediate(s)
    local original=s:save()
    local row=s:record("Timing","Inspect")
    assert(row.execution==T.Immediate and row.interruption==T.Exclusive)
    assert(s:query(1,row.query,{1})==1 and s:query(2,row.query,{1})==0)
    assert(not s:submit(2,"InspectNow",{1}) and original==s:save())
    assert(s:probe(1,{{command="InspectNow",args={1}}})[1].status=="waiting" and original==s:save())
    assert(s:submit(1,"InspectNow",{1}))
    local pending=s:entry(s:position(s:events("Represented")[1])).args[1]
    assert(pending==s:pending(1).work and #s:events("Committed")==0)
    protected(s)
    s=s:restore(s:save())
    protected(s)
    assert(s:answer(1,s:pending(1),2))
    assert(#s:events("Represented")==1 and s:work_state(pending).status=="suspended")
    assert(#s:events("Committed")==1 and #s:events("Finished")==0)
    s=s:restore(s:save())
    protected(s)
    assert(s:answer(1,s:pending(1),4))
    assert(#s:events("Finished")==1 and #s:events("Window")==0 and s:get(2,"points")==4)
    assert(s:query(1,"Protected",{})==0 and s:save()==s:replay():save())
end

local function queued(s)
    assert(s:submit(1,"Queue",{1}) and s:query(1,"Protected",{})==0)
    local work=s:query(1,"Top",{})
    local offer=s:pending(1)
    assert(offer.work==work and s:work_state(work).request==s:event(offer.id))
    assert(s:submit(2,"TakeOver",{}) and not s:pending(1))
    assert(s:pending(2).work==work and s:work_control(work).controller==1)
    assert(s:answer(2,s:pending(2),3) and s:work_state(work).request==0)
    assert(#s:events("Window")==1 and s:query(1,"Top",{})==work and s:work(work).link==1)
    assert(s:submit(1,"Next",{}) and s:answer(1,s:pending(1),5))
    assert(s:get(3,"points")==5 and s:save()==s:replay():save())
end

local function withdrawn(s)
    assert(s:submit(1,"Queue",{1}))
    assert(s:submit(2,"Withdraw",{}))
    s=s:restore(s:save())
    assert(s:work_state(s:pending(1).work).status=="cancelled")
    assert(s:answer(1,s:pending(1),2))
    assert(not s:pending(1) and s:query(1,"Depth",{})==0)
    assert(#s:events("Window")==0 and #s:events("Committed")==0 and s:save()==s:replay():save())
end

local function rewritten(s)
    assert(s:submit(1,"Queue",{1}))
    local first=s:query(1,"Top",{})
    assert(s:submit(2,"Replace",{}) and s:answer(1,s:pending(1),2))
    assert(s:query(1,"Top",{})==first and s:work(first).name=="Replacement")
    assert(#s:events("Window")==0 and #s:events("Committed")==0)
    assert(s:submit(1,"Next",{}) and #s:events("Finished")==1 and s:save()==s:replay():save())
end

local function scoped(s)
    assert(s:submit(1,"Scoped",{}))
    protected(s)
    assert(s:answer(1,s:pending(1),1) and s:query(1,"Protected",{})==0)
    assert(s:submit(2,"TakeOver",{}) and s:answer(2,s:pending(2),2))
    assert(s:save()==s:replay():save())
end

local function delegation(s)
    assert(s:submit(1,"Queue",{1}) and s:answer(1,s:pending(1),2))
    local other=s:query(1,"Top",{})
    assert(s:submit(1,"Queue",{1}) and s:answer(1,s:pending(1),3))
    assert(s:submit(1,"SelectTwice",{other}))
    local first=s:pending(1)
    assert(first.work==other and s:work_state(s:query(1,"Top",{})).request==0)
    assert(s:answer(1,first,2))
    local second=s:pending(1)
    local before=s:save()
    assert(not s:submit(1,"Delegate",{other,s:event(first.id),2}))
    assert(not s:submit(1,"Delegate",{s:query(1,"Top",{}),s:event(second.id),2}))
    assert(not s:submit(2,"Delegate",{other,s:event(second.id),2}))
    assert(s:save()==before and s:submit(1,"Delegate",{other,s:event(second.id),2}))
    assert(not s:pending(1) and s:pending(2).id==second.id and s:pending(2).work==other)
    assert(s:work_control(other).controller==1 and not s:answer(1,second,1))
    local transferred=false
    for i=second.id+1,s:size() do
        local row=s:entry(i)
        if row.kind=="transfer" then transferred=row.reference==second.id end
    end
    assert(transferred and s:answer(2,s:pending(2),3))
    assert(s:work_state(other).request==0 and s:save()==s:replay():save())
end

delegation(S.open(arg[1],book))
scoped(S.open(arg[1],book))
rewritten(S.open(arg[1],book))
withdrawn(S.open(arg[1],book))
immediate(S.open(arg[1],book))
queued(S.open(arg[1],book))
assert(not pcall(profile,T.Queued,T.Exclusive))
assert(not pcall(T.define,{activation=T.Event,execution=T.Maintained}))
assert(not pcall(T.define,{activation=T.Requested,execution=T.Queued,interruption=T.Open,allowance={}}))
assert(not pcall(T.define,{activation=T.Event,execution=T.Queued,interruption=T.Open,ordering="bad"}))
