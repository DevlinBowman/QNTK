-- A relay station needs a dispatcher to confirm each leg. A delay or private
-- reroute must never spend the next leg's confirmation or restart the delivery.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local engine=require("lua.strata")
local board=a.ref(3)
local function enter(stage) return a.invoke("Route.enter."..stage) end
local clock=S.Time.clock{name="Route",subject=board,field="stage",initial="idle",stages={
    {name="idle",code=0},
    {name="load",code=4,from={"idle","unload"}},
    {name="dispatch",code=7,from={"load"}},
    {name="unload",code=1,from={"dispatch"}},
    {name="done",code=9,from={"unload"}},
}}
local delayed=a.get(board,"delayed")
local leg=a.get(board,"leg")
local game=S.compose({
    entities={{id=1},{id=2},{id=3}},
    fields={{"delayed","bool",false},{"leg","int",0}},
    definitions={
        D.procedure("Load","",{
            a.set(board,"leg",a.add(leg,1)),
            a.when(a.eq(leg,1),{a.set(board,"delayed",true)}),
            enter("dispatch"),
        }),
        D.command("Clear","",{a.guard(delayed,"not delayed"),a.set(board,"delayed",false)}),
        D.command("Send","",{a.guard(a.eq(a.actor(),a.ref(1)),"wrong dispatcher"),a.invoke("Relay.release")}),
        D.procedure("Unload","",{
            a.let("skip",a.prompt("reroute",a.ref(2),0,1)),
            a.emit("Delivered",leg,a.var("skip")),
            a.let("end",a.either(a.eq(leg,2),a.eq(a.var("skip"),1))),
            a.when(a.var("end"),{enter("done")}),
            a.when(a.negate(a.var("end")),{enter("load")}),
        }),
        D.fact("Delivered","leg:int skip:int"),
        D.interrupt("Inspect","",{a.discard(a.prompt("verify",a.ref(1),0,1))}),
        D.procedure("Stall","",{}),
    },
},clock)
local function policy()
    return {scope=board,clock="Route",terminal="done",hold=delayed,limit=2,
        open={enter("load")},automatic={{"load","Load"},{"unload","Unload"}},
        released={{"dispatch","Route.enter.unload"}}}
end
local function install(spec) return S.Match.install(game,"Relay",spec) end
local function state(s,expected,stage)
    local before=s:save()
    local status=S.Match.inspect(s,1,"Relay")
    assert(status.stage==stage and status.state==expected,status.stage.." "..status.state)
    local signals=s:events("Route."..stage..".beginning")
    assert(status.boundary==(signals[#signals] or 0))
    assert(s:save()==before)
end
local function reject(s,actor,command,reason)
    local before=s:save()
    local entry=s:probe(actor,{{command=command,args={}}})[1]
    assert(not entry.ok and entry.reason==reason and before==s:save(),tostring(entry.reason))
    assert(not s:submit(actor,command,{}) and before==s:save())
end
local function finish(s,count)
    state(s,"complete","done")
    reject(s,1,"Send","match complete")
    assert(#s:events("Delivered")==count and #s:events("Route.done.beginning")==1)
    assert(s:save()==s:replay():save())
end

local s=engine.open(arg[1],install(policy()))
state(s,"setup","idle")
reject(s,1,"Send","not started")
assert(s:submit(1,"Relay.start",{}))
state(s,"held","dispatch")
reject(s,1,"Relay.start","already started")
reject(s,1,"Send","match gate closed")
assert(s:submit(1,"Clear",{}))
state(s,"release","dispatch")
reject(s,2,"Send","wrong dispatcher")
assert(s:submit(1,"Send",{}))
state(s,"input","unload")
assert(not s:pending(1) and s:pending(2).name=="reroute")
assert(s:submit(1,"Inspect",{}))
s=s:restore(s:save())
assert(s:answer(1,s:pending(1),1))
state(s,"input","unload")
local fast=s:fork()
assert(fast:answer(2,fast:pending(2),1))
finish(fast,1)
assert(s:answer(2,s:pending(2),0))
state(s,"release","dispatch")
assert(s:get(3,"leg")==2 and #s:events("Delivered")==1)
assert(s:submit(1,"Send",{}) and s:answer(2,s:pending(2),0))
finish(s,2)

-- A private question in the entry steps precedes the new beginning fact.
-- Never report the previous visit as evidence for the current one.
local function pending_boundary()
    local loop=S.Time.clock{name="Loop",subject=a.ref(1),field="phase",initial="idle",stages={
        {name="idle",code=0,from={"visit"}},
        {name="visit",code=1,from={"idle"},enter={a.discard(a.prompt("wait",a.ref(1),0,1))}},
    }}
    local book=S.compose({entities={{id=1}},definitions={
        D.command("Visit","",{a.invoke("Loop.enter.visit")}),
        D.command("Back","",{a.invoke("Loop.enter.idle")}),
    }},loop)
    local trial=engine.open(arg[1],book)
    for n=1,2 do
        assert(trial:submit(1,"Visit",{}) and trial:pending(1))
        assert(trial:query(1,"Loop.boundary",{})==0,"reused a previous visit")
        assert(trial:answer(1,trial:pending(1),1))
        assert(trial:query(1,"Loop.boundary",{})==trial:events("Loop.visit.beginning")[n])
        assert(trial:submit(1,"Back",{}))
    end
end
pending_boundary()

local invalid=policy()
invalid.automatic[1]={"dispatch","Load"}
assert(not pcall(install,invalid))
invalid.automatic[1]={"done","Load"}
assert(not pcall(install,invalid))
invalid.automatic[1]={"missing","Load"}
assert(not pcall(install,invalid))
invalid=policy()
invalid.resume={"Missing"}
assert(not pcall(install,invalid))
invalid=policy()
invalid.limit=0
assert(not pcall(install,invalid))
local loop=policy()
loop.automatic[1]={"load","Stall"}
local stalled=engine.open(arg[1],install(loop))
local saved=stalled:save()
local ok,why=stalled:submit(1,"Relay.start",{})
assert(not ok and why:find("stabilization budget exhausted",1,true) and saved==stalled:save(),why)
