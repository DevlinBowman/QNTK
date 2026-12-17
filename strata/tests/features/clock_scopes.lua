-- A shipping run repeats a gated leg. A policy spans stages in separate
-- branches, while an outstanding choice holds the exact leg across restore.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local engine=require("lua.strata")
local board=a.ref(1)
local function enter(stage) return a.invoke("Route.enter."..stage) end
local function layout()
    return {name="Route",subject=board,field="stage",initial="idle",sequence=true,
        sets={manual={"load","inspect"},operating={"leg","dispatch"}},
        stages={
            {scope="run",stages={
                {name="idle",code=0},
                {name="load",code=3},
                {scope="leg",stages={
                    {name="depart",code=6,from={"load","dispatch"},automatic="Depart"},
                    {name="inspect",code=4},
                }},
                {name="dispatch",code=7,released={branches={
                    {when=a.both(a.eq(a.get(board,"visits"),1),a.negate(a.get(board,"rerouted"))),to="depart",before={
                        a.discard(a.prompt("again",board,0,1)),
                    }},
                    {to="done"},
                }}},
            }},
            {name="done",code=9,from={"run"}},
        }}
end

local function build()
    local clock=S.Time.clock(layout())
    local game=S.compose({
        entities={{id=1},{id=2}},
        fields={{"visits","int",0},{"rerouted","bool",false}},
        definitions={
            D.command("Advance","",{
                a.guard(clock.within("manual"),"not a manual stage"),
                a.when(clock.within("leg"),{enter("dispatch")}),
                a.when(a.invoke("Route.is.load"),{enter("depart")}),
            }),
            D.command("Release","",{a.invoke("Job.release")}),
            D.procedure("Depart","",{
                a.set(board,"visits",a.add(a.get(board,"visits"),1)),
                a.discard(a.prompt("verify",a.ref(2),0,1)),enter("inspect"),
            }),
            D.interrupt("Change","",{a.set(board,"rerouted",true)}),
            D.interrupt("Jump","",{enter("done")}),
            D.command("Finish","",{enter("done")}),
        },
    },clock)
    return S.Match.install(game,"Job",{scope=board,clock="Route",terminal="done",open={enter("load")}})
end

local function verify(s,status,stage,path,manual,operating)
    local info=S.Match.inspect(s,1,"Job")
    assert(info.stage==stage and info.state==status and table.concat(info.path,"/")==path)
    assert(s:query(1,"Route.in.manual",{})==manual)
    assert(s:query(1,"Route.in.operating",{})==operating)
    assert(s:query(1,"Route.in.run",{})==(stage=="done" and 0 or 1))
end

local s=engine.open(arg[1],build())
verify(s,"setup","idle","run/idle",0,0)
assert(s:submit(1,"Job.start",{}))
verify(s,"ready","load","run/load",1,0)
local branch=s:fork()
assert(branch:submit(1,"Finish",{}))
verify(branch,"complete","done","done",0,0)
assert(s:submit(1,"Advance",{}))
for leg=1,2 do
    verify(s,"input","depart","run/leg/depart",0,1)
    s=s:restore(s:save())
    assert(s:answer(2,s:pending(2),1))
    verify(s,"ready","inspect","run/leg/inspect",1,1)
    assert(s:submit(1,"Advance",{}))
    verify(s,"release","dispatch","run/dispatch",0,1)
    local before=s:save()
    local probe=s:probe(1,{{command="Advance"}})[1]
    assert(not probe.ok and probe.reason=="not a manual stage")
    assert(not s:submit(1,"Advance",{}) and before==s:save())
    local boundary=S.Match.inspect(s,1,"Job").boundary
    assert(s:query(1,"Route.choose.dispatch",{})==leg and s:save()==before)
    assert(s:submit(1,"Release",{}))
    if leg==1 then
        assert(s:pending(1).name=="again")
        local frozen=s:save()
        local ok,reason=s:submit(1,"Jump",{})
        assert(not ok and reason=="clock transition in progress" and s:save()==frozen,"stolen gate")
        assert(s:submit(1,"Change",{}) and s:query(1,"Route.choose.dispatch",{})==2)
        s=s:restore(s:save())
        assert(s:answer(1,s:pending(1),1))
    end
    local chosen=S.Time.choice(s,1,"Route",boundary)
    assert(chosen.branch==leg and chosen.to==(leg==1 and "depart" or "done"))
    assert(chosen.from=="dispatch" and chosen.boundary==boundary)
end
verify(s,"complete","done","done",0,0)
assert(s:save()==s:replay():save())

-- A loop may be entirely player driven. No fake automatic procedure is needed.
local function manual()
    local clock=S.Time.clock{name="Simple",subject=board,field="stage",sequence=true,
        stages={{name="open",released="Simple.enter.done"},{name="done",code=1}}}
    assert(clock.stages.open.code==2)
    local game=S.compose({entities={{id=1}},definitions={
        D.command("End","",{a.invoke("Manual.release")}),
    }},clock)
    local book=S.Match.install(game,"Manual",{scope=board,clock="Simple",terminal="done"})
    local m=engine.open(arg[1],book)
    assert(m:submit(1,"Manual.start",{}) and S.Match.inspect(m,1,"Manual").state=="release")
    assert(m:submit(1,"End",{}) and S.Match.inspect(m,1,"Manual").state=="complete")
    assert(m:save()==m:replay():save())
end
manual()

local function invalid(change)
    local spec=layout()
    change(spec)
    assert(not pcall(S.Time.clock,spec))
end
invalid(function(spec) spec.stages[1].stages[3].stages[1].automatic={to="idle"} end)
invalid(function(spec) spec.stages[1].stages[3].stages[1].automatic={branches={{when=true,to="inspect"}}} end)
invalid(function(spec) spec.stages[2].code=0 end)
invalid(function(spec) spec.stages[2].from={"missing"} end)
invalid(function(spec) spec.sets.bad={"lost"} end)
invalid(function(spec) spec.sets.inspect={"load"} end)
invalid(function(spec) spec.stages[2].released="X" spec.stages[2].automatic="Y" end)
invalid(function(spec) spec.stages[1].stages[3].scope="run" end)
invalid(function(spec) spec.stages[1].stages[3].stages={} end)
