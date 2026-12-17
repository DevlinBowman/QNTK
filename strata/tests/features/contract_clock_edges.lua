-- Overlapping clock scopes must select a stage only once. A deferred
-- return has no destination until its parent transition records one.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local desk=a.ref(1)
local function clock(stages)
    return S.Time.clock{name="Route",subject=desk,field="stage",stages=stages}
end
local function invalid(reason,stage)
    local ok,why=pcall(clock,{{scope="left",stages={{name="start"}}},{scope="right",stages={stage}}})
    assert(not ok and why:find(reason,1,true),tostring(why))
end
invalid("missing clock name",{name=""})
invalid("expected integer clock code",{name="next",code=1.5})
invalid("restart must name an enclosing scope",{name="next",restart="left"})
for _,policy in ipairs({"automatic","released"}) do
    invalid("invalid clock continuation",{name="next",[policy]=""})
    invalid("invalid manual continuation",{name="next",manual={},[policy]="start"})
end
local route=clock({
    {name="idle"},
    {scope="active",stages={{name="play",from={"idle"},released={
        before={a.emit("Step",1)},
        branches={{when=a.get(desk,"ready"),cause=a.history("Marker"),to="done",before={a.emit("Step",2)}},
            {to="review",defer={at="review",to="done"}}},
    }}}},
    {name="review",from={"idle","play"},released={resume=true}},
    {name="done",from={"active","play","review"}},
})
local book=S.compose({
    entities={{id=1}},fields={{"ready","bool",false}},definitions={
        D.fact("Step","n:int"),D.fact("Marker",""),
        D.fact("Partial","from:int"),D.fact("Short","from:int to:int"),
        D.command("Review","",{route.enter("review")}),
        D.command("Enable","",{
            a.set(desk,"ready",true),a.emit("Partial",1),a.emit("Short",1,2),
        }),
        D.command("Release","",{a.invoke("Visit.release")}),
    },
},route)
local game=S.Match.install(book,"Visit",{clock=route,terminal="done",open={route.enter("play")}})
local s=require("lua.strata").open(arg[1],game)
local function preview() return S.Time.preview(s,1,"Route") end
C.equal("no plan",preview(),nil)
C.command(s,1,"Visit.start",{})
local direct=s:fork()
C.command(direct,1,"Review",{})
C.equal("no deferred parent",S.Time.preview(direct,1,"Route"),nil)
local boundary=S.Match.inspect(s,1,"Visit").boundary
C.equal("fallback",preview().to,"review")
C.equal("no choice yet",S.Time.choice(s,1,"Route",boundary),nil)
C.command(s,1,"Enable",{})
C.equal("missing cause",preview().cause,nil)
for _,name in ipairs({"Partial","Short"}) do
    local ok,why=pcall(S.Time.transition,s,"Route",s:events(name)[1])
    assert(not ok and why:find("expected clock boundary",1,true),tostring(why))
end
C.command(s,1,"Release",{})
s=C.recover(s)
local chosen=S.Time.choice(s,1,"Route",boundary)
C.equal("chosen destination",chosen.to,"done")
C.equal("no invented cause",chosen.cause,nil)
local events=s:events("Step")
C.equal("once per edge",#events,2)
for i,id in ipairs(events) do C.equal("common before branch",s:inputsAt(id,"Step").n,i) end
