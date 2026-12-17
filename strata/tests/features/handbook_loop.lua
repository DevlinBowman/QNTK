-- Run the handbook's inspection loop. Two independent waivers must keep
-- their original sources through a restart, a private answer and replay.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Engine=require("lua.strata")
local desk=a.ref(3)
local clock=S.Time.clock{
    name="Trip",subject=desk,field="stage",sequence=true,
    stages={
        {name="idle"},
        {scope="leg",stages={
            {name="inspect",from={"idle","send"},restart="leg",
                released={branches={
                    {when=a.invoke("Waiver.active",desk),to="send",before={a.emit("Used",desk)}},
                    {to="review"},
                }}},
            {name="review",automatic={to="send",before={
                a.discard(a.prompt("Confirm",a.ref(2),1,1)),
            }}},
            {name="send",from={"inspect","review"},released={branches={
                {when=a.get(desk,"finished"),to="done"},{to="inspect"},
            }}},
        }},
        {name="done"},
    },
}
local waiver=S.Time.schedule("Waiver",{event="Used",key="desk",queued=true})
assert(not waiver.start and not waiver.allowed.start and waiver.enqueued=="Waiver.enqueued")
local base=S.compose({
    entities={{id=1},{id=2},{id=3}},fields={{"finished","bool",false}},
    definitions={
        D.fact("Used","desk:ref"),
        D.query("MayGrant","","bool",waiver.allowed.enqueue(desk)),
        D.query("Outstanding","","int",waiver.uses(desk)),
        D.command("Grant","",{waiver.enqueue(desk)}),
        D.command("Cancel","",{waiver.cancel(desk)}),
        D.command("Finish","",{a.set(desk,"finished",true)}),
        D.command("Next","",{
            a.guard(a.eq(a.actor(),a.ref(1)),"dispatcher only"),
            a.invoke("Run.release"),
        }),
    },
},clock,waiver)
local game=S.Match.install(base,"Run",{
    scope=desk,clock="Trip",terminal="done",open={a.invoke("Trip.enter.inspect")},
})
local s=Engine.open(arg[1],game)
local function state() return S.Match.inspect(s,1,"Run") end
local function origin() return s:query(1,"Waiver.origin",{3}) end
local function nextStage(name)
    assert(s:submit(1,"Next",{}))
    assert(state().stage==name)
end
assert(s:submit(1,"Run.start",{}))
assert(s:submit(1,"Grant",{}))
assert(s:query(1,"MayGrant",{})==1 and s:query(1,"Outstanding",{})==1)
local first=origin()
assert(first~=0 and s:submit(1,"Grant",{}) and origin()==first)
local cancelled=s:fork()
assert(cancelled:submit(1,"Cancel",{}) and cancelled:query(1,"Waiver.origin",{3})==0)
assert(cancelled:submit(1,"Grant",{}) and cancelled:query(1,"Waiver.origin",{3})~=first)
assert(cancelled:submit(1,"Next",{}) and cancelled:query(1,"Waiver.active",{3})==0)
local checkpoint=s:save()
assert(not s:submit(2,"Next",{}) and s:save()==checkpoint)
assert(s:probe(1,{{command="Next"}})[1].ok and s:save()==checkpoint)
local leg=state().visits.leg
for i=1,2 do
    local source=origin()
    local grant=s:events("Waiver.enqueued")[i]
    assert(source==s:entry(s:position(grant)).args[2])
    local opening=state().boundary
    nextStage("send")
    local event=s:events("Waiver.fired")[i]
    assert(s:entry(s:position(event)).args[3]==source)
    assert(S.Time.choice(s,1,"Trip",opening).to=="send" and state().visits.leg==leg)
    nextStage("inspect")
    assert(state().visits.leg~=leg)
    leg=state().visits.leg
    s=s:restore(s:save())
end
assert(origin()==0)
nextStage("review")
assert(state().state=="input" and s:pending(2).name=="Confirm" and not s:pending(1))
s=s:restore(s:save())
assert(s:answer(2,s:pending(2),1) and state().stage=="send")
assert(s:submit(1,"Finish",{}))
nextStage("done")
assert(state().state=="complete" and s:save()==s:replay():save())
