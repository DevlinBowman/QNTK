-- A capture may disappear while represented, or lose its selected work
-- during either prompt. Keep enrollment, cancellation and earning distinct.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local T=S.Timing
local C=require("tests.contracts.check")
local one,two=a.ref(1),a.ref(2)
local profile=T.define{activation=T.Event,execution=T.Queued,interruption=T.Open,ordering=T.Stable}
local function reject(reason,row)
    row.proc,row.controller="Review",one
    local ok,why=pcall(T.admit,profile,row)
    assert(not ok and why:find(reason,1,true),why)
end
reject("existing work already",{work=a.opening(),args={}})
reject("planned admission",{plan={},args={}})
reject("planned admission",{plan={},events={}})
reject("activation requires fresh",{work=a.opening(),activation=a.opening()})
reject("capture requires a fresh",{capture=a.opening()})
local function slot(chooser)
    return {name="task",chooser=chooser,
        items=function() return a.filter(a.work_items(),"job",a.matching_at(a.var("job"),"Job")) end,
        accepts=function(item) return a.matching_at(item,"Job") end}
end
local function admit(chooser)
    local receipt=a.var("token")
    return T.admit(profile,{
        proc="Review",controller=one,chooser=two,events={slot(chooser)},args={a.opening(),a.empty()},
        slots={{name="lead",items=function() return a.list(one,two) end}},
        intent=a.list(two),intentBy=one,parameter="people",capture=receipt,activation=receipt,
        earning={binding=a.id(one),source=a.id(two),subject=a.id(one)},
        represented=function(id) return {a.emit("Shown",id)} end,
        withdrawn=function(id) return {a.emit("Lost",id)} end,
    })
end
local function request(name,chooser)
    return D.command(name,"",{a.let("token",a.publish("Token")),admit(chooser)})
end
local game=S.compose({entities={{id=1},{id=2}},fields={{"stop","bool",false}},definitions={
    D.fact("Token",""),D.fact("Shown","job:event"),D.fact("Lost","job:event"),
    D.command("Stop","",{a.set(one,"stop",true)}),
    D.command("Post","",{},"event",a.enqueue(one,"Job")),
    D.procedure("Job","",{}),D.procedure("Review","task:event people:list",{}),
    D.interrupt("Remove","job:event",{a.cancel_at(a.arg("job"))}),
    request("Default"),request("Override",one),T.source("Current"),
},rules={D.rule("after","StopClaim","Timing.claimed",{
    a.when(a.get(one,"stop"),{a.cancel_at(a.arg("work"))}),
})}},T.library{Review=profile})
local s=require("lua.strata").open(arg[1],game)
local function rejected(branch,shown,withdrawn)
    branch=C.recover(branch)
    local job=C.only(branch,"Timing.claimed").work
    C.equal("claimed then rejected",C.only(branch,"Timing.rejected").work,job)
    C.equal("removed once",branch:work_state(job).status,"cancelled")
    C.equal("represented",#branch:events("Shown"),shown)
    C.equal("external removal",#branch:events("Lost"),withdrawn)
    C.equal("no earning",T.inspect(branch,1,job),nil)
    C.equal("no live source",branch:query(1,"Current",{job}),0)
end
local empty=s:fork()
C.command(empty,1,"Default",{})
rejected(empty,1,0)
local target=assert(s:submit(1,"Post",{}))
local stopped=s:fork()
C.command(stopped,1,"Stop",{})
C.command(stopped,1,"Default",{})
rejected(stopped,0,1)
for actor,command in ipairs({"Override","Default"}) do
    local start=s:fork()
    assert(start:submit(1,command,{}))
    local current=C.only(start,"Shown").job
    C.equal("private offer",start:pending(3-actor),nil)
    for _,remove in ipairs({target,current,0}) do
        local branch=start:fork()
        if remove~=0 then C.command(branch,1,"Remove",{remove}) end
        branch=C.recover(branch)
        assert(branch:answer(actor,branch:pending(actor),target))
        if remove==0 then
            local offer=branch:pending(2)
            C.list("different intent author",offer.choices,{1,2})
            assert(branch:answer(2,offer,1))
            branch=C.recover(branch)
            C.equal("earned source",branch:query(1,"Current",{current}),2)
            local args=branch:work(current).args
            C.equal("selected job",args[1],target)
            C.list("named target slot",branch:items(args[2]),{1})
        else rejected(branch,1,remove==current and 1 or 0) end
    end
end
