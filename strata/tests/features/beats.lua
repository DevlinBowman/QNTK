-- A shipping desk resolves amendments before dispatch. Removing the last
-- job cannot move the clock while a private routing decision is outstanding.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local engine=require("lua.strata")
local one,two,board=a.ref(1),a.ref(2),a.ref(3)
local clock=S.Time.clock{name="Shift",subject=board,field="stage",stages={
    {name="idle"},
    {scope="service",stages={
        {name="desk",from={"idle","desk"},restart="service",automatic={to="sent"}},
    }},
    {name="sent",from={"desk"}},
}}
local desk=clock.beat("desk")
local shift=clock.beat("service")
local eligible=a.filter(a.list(one,two),"seat",a.negate(a.get(a.var("seat"),"away")))
local stack=S.Prefabs.stack("Review",{scope=board,first=1,participants=eligible,beat=shift})
local job=D.procedure("Delivery","stop:int parcel:int",{
    a.discard(a.prompt("route",one,0,2)),a.emit("Delivered",a.arg("parcel")),
})
local function setup(commands,fragment)
    local defs={job,D.fact("Delivered","parcel:int")}
    for _,command in ipairs(commands) do defs[#defs+1]=command end
    return S.compose({entities={{id=1},{id=2},{id=3}},fields={{"away","bool",false}},
        definitions=defs},fragment)
end
local function open()
    local game=setup({
        D.command("Amend","",{stack.declare("Delivery",7,22)}),
        D.command("Redirect","work:event",{
            a.retarget_at(a.arg("work"),"Delivery","stop",9),
            a.handoff_at(a.arg("work"),two),
        }),
        D.command("Restart","",{clock.enter("desk")}),
        D.interrupt("Leave","",{a.set(two,"away",true),stack.refresh()}),
    },stack)
    local book=S.Match.install(S.compose(game,clock),"Route",{
        clock=clock,terminal="sent",pending=stack,
        open={clock.enter("desk"),stack.declare("Delivery",3,11)},
    })
    return engine.open(arg[1],book)
end
local declared=S.compose({entities={{id=1},{id=2},{id=3}}},clock,stack)
local function conflict(schedule,view)
    local ok,reason=pcall(S.Match.install,declared,"Route",{clock=schedule,pending=view,terminal="sent"})
    assert(not ok and reason:find("conflicting",1,true))
end
conflict(clock,S.Prefabs.queue("Review"))
conflict(S.Time.clock{name="Shift",subject=board,field="stage",stages={{name="idle"},{name="sent"}}},stack)
local function inspect(s,actor) return S.Match.inspect(s,actor,"Route") end
local function jobs(s) return S.Pending.items(s,1,"Review") end
local s=open()
assert(not inspect(s,1).authority and s:submit(1,"Route.start",{}))
local state=inspect(s,2)
assert(state.state=="held" and state.holds.stack and state.authority.canPass)
assert(state.visits.desk==s:query(1,desk.query,{}) and state.visits.service==s:query(1,shift.query,{}))
local original=jobs(s)[1]
assert(original.inputs.parcel==11 and original.inputs.stop==3)
local changed=s:fork()
assert(changed:submit(1,"Redirect",{original.work}))
local updated=jobs(changed)[1]
assert(updated.work==original.work and updated.inputs.stop==9 and updated.controller==2)
updated.inputs.stop=99
assert(jobs(changed:replay())[1].inputs.stop==9 and jobs(s)[1].inputs.stop==3)
local before=s:save()
assert(not s:probe(1,{{command="Amend",args={}}})[1].ok and not s:submit(1,"Amend",{}) and before==s:save())
local restarted=s:fork()
assert(restarted:submit(2,"Review.pass",{}) and restarted:submit(1,"Restart",{}))
assert(inspect(restarted,1).visits.service~=state.visits.service)
assert(restarted:submit(1,"Review.pass",{}) and not restarted:pending(1))
assert(#jobs(restarted)==1 and restarted:save()==restarted:replay():save())
assert(s:submit(2,"Amend",{}))
local list=jobs(s)
assert(list[1].inputs.parcel==22 and list[2].work==original.work)
assert(s:submit(1,"Review.pass",{}) and s:submit(2,"Review.pass",{}))
assert(s:resolving().work==list[1].work and s:resolving().inputs.parcel==22)
assert(s:answer(1,s:pending(1),1))
for i=1,2 do
    local actor=inspect(s,1).authority.canPass and 1 or 2
    assert(s:submit(actor,"Review.pass",{}))
end
s=s:restore(s:save())
assert(#jobs(s)==0 and s:resolving().work==original.work and s:resolving().inputs.parcel==11)
assert(inspect(s,2).state=="input" and not inspect(s,1).authority.canPass and not s:pending(2))
assert(s:submit(2,"Leave",{}) and inspect(s,1).boundary==state.boundary)
assert(s:answer(1,s:pending(1),2) and inspect(s,1).state=="complete")
assert(#s:events("Shift.sent.beginning")==1 and #s:events("Delivered")==2)
assert(s:query(1,desk.query,{})==0 and s:query(1,shift.query,{})==0 and s:save()==s:replay():save())

-- The same jobs can instead drain in arrival order without pass commands.
local queue=S.Prefabs.queue("Route")
local q=engine.open(arg[1],setup({
    D.command("Load","",{a.queue(one,"Delivery",3,11),a.queue(two,"Delivery",7,22)}),
    D.command("Dispatch","",{queue.drain()}),
},queue))
assert(q:submit(1,"Load",{}))
local waiting=S.Pending.items(q,1,"Route")
assert(waiting[1].inputs.parcel==11 and waiting[1].work==q:query(1,"Route.pending",{1}))
assert(q:submit(1,"Dispatch",{}))
for _,work in ipairs(waiting) do
    q=q:restore(q:save())
    assert(q:resolving().work==work.work and q:answer(1,q:pending(1),0))
end
assert(#q:events("Delivered")==2 and q:submit(1,"Dispatch",{}) and q:save()==q:replay():save())
