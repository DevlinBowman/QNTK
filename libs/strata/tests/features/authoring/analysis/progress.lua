-- Separate advertised route failures and incomplete observations from certified
-- stalls, including after a checkpoint. Keep trusted causes out of player messages.
local S=require("lua.strata")
local bind=require("lua.viewer")
local D=require("lua.standard.definition")
local a=require("lua.author")
local R=require("lua.standard.selection")
local x=a.ref(1)
local skip=R.choose("skip",{chooser=x,items=a.empty(),unavailable={},policy="skip",
    apply=function() return {} end})
local s=S.open(arg[1],{entities={{id=1}},definitions={
    D.query("Allowed","","bool",true),
    D.command("Broken","",{a.discard(a.div(1,0))}),
    D.command("Optional","",skip),
    D.command("Ask","",{
        a.let("n",a.prompt("amount",x,1,2)),
        a.guard(a.lt(2,a.var("n")),"no admissible answer"),
    }),
    D.command("Two","",{a.require_pool(x,2,a.count(a.unique(a.list(x,x))),"need two")}),
}})
local endpoint=bind(s,1,{disclosure="legal",fields={},candidates=function()
    return {{command="Broken",probe={query="Allowed"}}}
end})
local route=endpoint{version=1,kind="view"}.routes[1].route
local message={kind="preview",version=1,revision=0,route=route,id="one"}
assert(not endpoint(message) and not s:diagnostic())
message.kind="submit"
local result,reason=endpoint(message)
assert(not result and reason=="unavailable" and s:revision()==0)
assert(s:diagnostic().code=="route.failed" and s:diagnostic().cause.category=="fault")
assert(not s:submit(1,"Two",{}))
assert(s:diagnostic().code=="choice.insufficient" and s:diagnostic().eligible==1)
assert(s:submit(1,"Optional",{}) and s:diagnostic().policy=="skip")
local e={revision=1,terminal=false,automatic=0,wakeups=0,viable=0}
local function evidence() return e end
s:watch_progress(evidence)
assert(s:diagnostic().code=="progress.suspected")
local saved=s:save()
local idle=S.open(arg[1],{entities={{id=1}},definitions={D.query("Idle","","bool",true)}})
local empty=idle:save()
idle:watch_progress(function(session)
    return {revision=session:revision(),terminal=false,automatic=0,wakeups=0,viable=0,complete=true,allActors=true}
end)
assert(idle:restore(empty):diagnostic().code=="progress.session_stalled" and idle:save()==empty)
e.wakeups=1
assert(not s:restore(saved):diagnostic())
assert(s:submit(1,"Ask",{}) and not s:diagnostic())
local q=s:pending(1)
e={revision=2,terminal=false,automatic=0,wakeups=0,viable=0,mandatory=true,
    complete=true,request=q.id,chooser=1}
assert(not s:answer(1,q,3))
assert(s:diagnostic().code=="progress.continuation_stalled")
assert(s:diagnostic().cause.code=="input.not_offered" and s:pending(1).id==q.id)
local paused=s:save()
for value=q.min,q.max do
    local ok,why=s:answer(1,q,value)
    assert(not ok and why=="no admissible answer" and s:save()==paused)
    assert(s:diagnostic().code=="progress.continuation_stalled" and s:diagnostic().cause.code=="rule.refused")
end
s=s:restore(paused)
assert(s:diagnostic().code=="progress.continuation_stalled" and s:pending(1).id==q.id)
local revision=s:revision()
s:watch_progress(function(session) session:submit(1,"Ask",{}) end)
assert(s:revision()==revision and s:diagnostic().code=="progress.observer_failed")
s:watch_progress(nil)
assert(not s:diagnostic())
