-- A routed review earns a choice of pending shipments. Only a confirmed,
-- still-live shipment grants review authority after an interruption.
local S=require("lua.standard")
local T=S.Timing
local a=require("lua.author")
local D=require("lua.standard.definition")
local profile=T.define{activation=T.Event,execution=T.Queued,interruption=T.Open,ordering=T.Stable}
local job=S.Symbols.define("Concept","Shipment",{identity="event"})
local jobs=S.Pending.domain(job)
local plan=S.Targets.define{targets={S.Targets.bind("job",jobs:selector("ShipmentChoice"))}}
local base={entities={{id=1},{id=2}},routes={D.route("Receiver",1,"Eligible")},definitions={
    D.query("Eligible","","bool",true),D.fact("Signal",""),
    D.command("Review","",{a.emit("Signal")}),
    D.command("File","",{
        a.let("work",a.enqueue(a.actor(),"Ship")),jobs.contract(a.var("work")),
    },"event",a.var("work")),
    D.interrupt("Remove","work:event",{a.cancel_at(a.arg("work"))}),
    D.procedure("Ship","",{}),
}}

local function book(project)
    local channel=T.channel("Review",profile,{params="recipient:ref cause:event"})
    channel:listen{
        name="ReviewOrder",family="Receiver",event="Signal",subject=a.ref(1),
        key=function() return 1 end,members=function() return a.list(a.ref(1)) end,
        controller=function() return a.ref(2) end,
        arguments=project or function(_,_,player,cause) return {cause=cause,recipient=player} end,
    }
    channel:route(1,"AdmitReview",{T.admit(profile,{
        proc="Inspect",plan=plan,controller=a.arg("recipient"),
        activation=a.arg("cause"),capture=a.arg("capture"),
    })})
    local _,_,params=plan:resolution()
    local dispatch=T.events("Dispatch",base,{scope=a.ref(1),channels={channel}})
    return S.compose(base,T.library{},dispatch,jobs.contract:build(),{
        definitions={D.procedure("Inspect",params,{})},
    })
end

return function(lib)
    local ok,why=pcall(book,function() return {cause=1} end)
    assert(not ok and why:find("missing capture field recipient",1,true))
    ok,why=pcall(book,function() return {recepient=1} end)
    assert(not ok and why:find("unexpected capture field recepient",1,true))
    local s=require("lua.strata").open(lib,book())
    local first=assert(s:submit(1,"File",{}))
    local second=assert(s:submit(1,"File",{}))
    assert(s:submit(1,"Review",{}))
    local capture=s:events("ReviewCaptured")[1]
    local work=s:pending(2).work
    assert(T.inspectCapture(s,1,capture).status=="targeting" and #s:events("ShipmentTarget")==0)
    local interrupted=s:fork()
    assert(interrupted:submit(1,"Remove",{second}))
    assert(interrupted:answer(2,interrupted:pending(2),second))
    assert(T.inspectCapture(interrupted,1,capture).status=="rejected")
    assert(#interrupted:events("ShipmentTarget")==0 and interrupted:save()==interrupted:replay():save())
    s=s:restore(s:save())
    assert(s:answer(2,s:pending(2),first))
    local result=T.inspectCapture(s,1,capture)
    assert(result.inputs.key==1 and result.inputs.recipient==2 and result.inputs.cause==result.cause)
    assert(result.status=="admitted" and result.cause==s:events("Signal")[1])
    assert(s:query(1,jobs.selected.name,{work,first})==1 and #s:events("ShipmentTarget")==1)
    assert(s:save()==s:replay():save())
end
