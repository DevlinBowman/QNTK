-- Keep a scheduling gate closed while a job resolves. The caller can recover
-- from a failed child, then branch on an independent final disposition.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local engine=require("lua.strata")
local root=a.ref(1)
local function enter(name) return a.invoke("Flow.enter."..name) end
local clock=S.Time.clock{
    name="Flow",subject=root,field="stage",initial="setup",sequence=true,
    stages={
        {name="setup",code=0},
        {scope="shift",stages={
            {name="load",code=1},
            {name="processing",code=2,automatic="Inspect"},
        }},
        {name="done",code=3},
    },
}
local job=a.get(root,"job")
local mode=a.arg("mode")
local function inspect()
    local function flag(state,value)
        return a.when(a.work_is(job,state),{a.set(root,"outcome",value)})
    end
    return D.procedure("Inspect","",{
        flag("resolved",1),flag("invalidated",2),flag("failed",3),
        a.guard(a.lt(0,a.get(root,"outcome")),"advanced before resolution"),enter("done"),
    })
end
local function build()
    local game=S.compose({
        entities={{id=1},{id=2}},fields={{"job","event",0},{"outcome","int",0}},
        definitions={
            D.command("Queue","mode:int",{
                a.set(root,"job",a.enqueue(root,"Process",mode)),enter("processing"),
            }),
            D.command("Run","",{a.resolve()}),
            D.ability("Decline","",{a.require_available(false,"unavailable detail")}),
            D.ability("Nested","",{a.require_available(false,"child only")}),
            D.procedure("Process","mode:int",S.Timing.resolve{
                requires={a.lt(0,mode)},effect="Try",apply={a.invoke("Try",mode)},
            }),
            D.ability("Try","mode:int",{a.invoke("Execute",mode)}),
            D.export(D.procedure("Execute","mode:int",{
                a.invoke("Decline"),
                a.discard(a.enqueue(root,"Nested")),a.resolve(),
                a.discard(a.prompt("confirm",a.ref(2),0,1)),
                a.require_available(a.eq(mode,1),"cannot finish"),
            })),
            inspect(),
        },
    },clock)
    return S.Match.install(game,"Shift",{scope=root,clock="Flow",terminal="done",
        holds={jobs=a.both(clock.within("shift"),a.lt(0,a.queued()))},open={enter("load")}})
end
local function scenario(mode,expected)
    local s=engine.open(arg[1],build())
    assert(s:submit(1,"Shift.start",{}) and s:submit(1,"Queue",{mode}))
    local work=s:get(1,"job")
    local held=S.Match.inspect(s,1,"Shift")
    assert(held.state=="held" and held.holds.jobs)
    assert(s:submit(1,"Run",{}))
    if mode>0 then
        assert(S.Match.inspect(s,1,"Shift").state=="input" and #s:events("Inspect")==0)
        assert(s:work_issue(work).reason=="unavailable detail" and not s:work_issue(work,2))
        s=s:restore(s:save())
        assert(s:answer(2,s:pending(2),1))
        if mode==2 then assert(s:work_issue(work).reason=="cannot finish") end
        assert(s:work_issue(work,mode).reason=="unavailable detail" and not s:work_issue(work,mode+1))
    else
        assert(not s:work_issue(work))
    end
    assert(s:get(1,"outcome")==expected and #s:events("Inspect")==1)
    assert(S.Match.inspect(s,1,"Shift").state=="complete" and s:save()==s:replay():save())
end
scenario(0,2)
scenario(1,1)
scenario(2,3)
