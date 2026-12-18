-- Restart nested beats and merge sibling paths. Only the active path
-- may publish exits even when several predecessors are legal.
local S=require("lua.standard")
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local T=S.Time
local function make(stages)
    return T.clock{name="Turn",subject=a.ref(1),field="stage",initial="Idle",stages=stages}
end
local function bad(reason,stage)
    C.rejects(reason,make,{{name="Idle"},stage})
end
bad("missing clock name",{name=""})
bad("missing clock name",{name=42})
bad("integer clock code",{name="X",code="3"})
bad("invalid clock continuation",{name="X",automatic=true})
bad("invalid manual continuation",{name="X",manual=true})
bad("invalid clock branch label",{name="X",automatic={to="Idle",label=1}})
bad("ambiguous clock return",{name="X",automatic={resume=false}})
bad("integer clock code",{name="X",code=0.25})
bad("invalid clock continuation",{name="X",automatic=""})
bad("invalid manual continuation",{name="X",manual={},released="X"})
bad("restart must name",{name="X",restart="Missing"})
bad("invalid clock branch label",{name="X",automatic={to="Idle",label=""}})
bad("ambiguous clock return",{name="X",automatic={resume=true,defer={}}})
local clock=make({
    {name="Idle",from={"A","B"}},
    {scope="Round",stages={
        {scope="Left",stages={{name="A",from={"Idle","A"},restart="Round"}}},
        {scope="Right",stages={{name="B",from={"Idle"}}}},
    }},
})
C.equal("unqualified beat",clock.beat().query,"Turn.boundary")
C.rejects("expected a clock stage",clock.beat,"Missing")
C.rejects("invalid duration export",T.duration,"Bad",{clock=clock,stage="A",export={start=1}})
C.rejects("invalid duration export",T.duration,"Bad",{clock=clock,stage="A",export={other=true}})
local duration=T.duration("Life",{clock=clock,scope="Round",edge="entered",
    export={start=true,cancel=false,remaining=true}})
for _,n in ipairs({"1",0,1.5,2^31}) do
    C.rejects("invalid interval",T.schedule,"Bad",{event="Tick",interval=n})
end
C.rejects("choose one expiration bucket",T.expiration,"Over",{field="stage",candidates=a.empty()})
local defs={D.fact("Blank",""),D.command("Empty","",{},"event",a.publish("Blank")),
    D.fact("Unrelated","from:int"),D.command("Mark","",{},"event",a.publish("Unrelated",1))}
for _,name in ipairs({"Idle","A","B"}) do
    defs[#defs+1]=D.command(name,"",{a.invoke("Turn.enter."..name)})
end
for _,key in ipairs({"Round","Left","Right"}) do
    local scope=clock.scopes[key]
    defs[#defs+1]=D.query(key,"","int",a.event_count(scope.exited))
end
local game=S.compose({entities={{id=1}},definitions=defs},clock,duration)
local s=require("lua.strata").open(arg[1],game)
local function visit(name,round,left,right)
    assert(s:submit(1,name,{}))
    for key,count in pairs({Round=round,Left=left,Right=right}) do
        C.equal("exit "..key,s:query(1,key,{}),count)
    end
end
C.rejects("expected clock boundary",T.transition,s,"Turn",assert(s:submit(1,"Empty",{})))
local mark=assert(s:submit(1,"Mark",{}))
C.rejects("expected clock boundary",T.transition,s,"Turn",mark)
visit("A",0,0,0)
visit("A",1,1,0)
visit("Idle",2,2,0)
visit("B",2,2,0)
visit("Idle",3,2,1)
C.recover(s)
