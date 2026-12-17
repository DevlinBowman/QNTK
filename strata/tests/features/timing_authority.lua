-- Show how a rulebook delegates a single answer or transfers a pending job.
-- Frozen intent, fresh offers and the original earning each have distinct authority.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local T=require("lua.standard").Timing
local a=require("lua.author")
local profile=T.define{activation=T.Event,execution=T.Queued,interruption=T.Open,ordering=T.Stable}

local function transfer(authority)
    return T.transfer{
        authority=authority,proc="Assign",work=a.arg("work"),request=a.arg("request"),
        recipient=a.arg("recipient"),allowed=a.eq(a.actor(),a.chooser()),
    }
end

local function candidates() return a.list(a.ref(3),a.ref(4)) end
local function pool(_,_,controller)
    local job=a.var("job")
    return a.filter(a.work_items(),"job",a.both(a.matching_at(job,"Job"),a.eq(a.owner_at(job),controller)))
end
local function accepts(job,_,controller)
    return a.eq(a.work_controller(job),a.id(controller))
end

local function admission()
    return T.admit(profile,{
        controller=a.actor(),proc="Assign",args={a.empty(),a.opening()},activation=a.anchor(),
        earning={binding=a.id(a.ref(3)),source=a.id(a.ref(3)),subject=a.id(a.ref(4))},
        intent=a.list(a.ref(3),a.get(a.actor(),"preferred")),
        slots={
            {name="first",items=function() return a.list(a.ref(4)) end},
            {name="second",items=candidates},
            {name="job",kind="event",items=pool,accepts=accepts},
        },
    })
end

local function nominated()
    return T.admit(profile,{
        controller=a.actor(),proc="Assign",args={a.empty(),a.opening()},
        intent=a.list(a.ref(1)),
        slots={{name="review",chooser=a.ref(3),items=function(_,controller)
            return a.list(controller)
        end}},
    })
end

local function game()
    local params="work:event request:event recipient:ref"
    local reject=transfer("both")
    reject[#reject+1]=a.guard(false,"late veto")
    local book={fields={{"preferred","ref",4}},entities={{id=1},{id=2},{id=3},{id=4}},definitions={
        D.procedure("Job","",{}),
        D.command("Open","",{},"event",a.enqueue(a.actor(),"Job")),
        D.command("Start","",{admission()}),
        D.command("Nominate","",{nominated()}),
        D.procedure("Assign","targets:list job:event",{a.emit("Assigned",a.controller(),a.arg("job"))}),
        D.fact("Assigned","who:ref job:event"),
        D.interrupt("Both",params,transfer("both")),
        D.interrupt("Choice",params,transfer("choice")),
        D.interrupt("Control",params,transfer("control")),
        D.interrupt("Veto",params,reject),
        D.interrupt("ChangeDefault","",{a.set(a.actor(),"preferred",a.ref(3))}),
        D.interrupt("Remove","",{a.cancel()}),
        D.interrupt("Depart","old:ref job:event",{a.cancel_at(a.arg("job")),a.retire(a.arg("old"))}),
        D.command("Finish","",{a.resolve()}),
    }}
    return D.compose(book,T.library{Assign=profile})
end

local function start()
    local s=S.open(arg[1],game())
    local jobs={assert(s:submit(1,"Open",{})),assert(s:submit(2,"Open",{}))}
    assert(s:submit(1,"Start",{}))
    local q=assert(s:pending(1))
    assert(q.name=="first" and q.work and not s:pending(2))
    return s,jobs,q.work,{q.work,s:event(q.id),2}
end

local function scenario(mode,chooser,controller)
    local s,jobs,work,args=start()
    local before=s:save()
    local probe=s:probe(1,{{command=mode,args=args},{command="Veto",args=args}})
    assert(probe[1].ok and not probe[2].ok and probe[2].reason=="late veto")
    assert(s:save()==before and s:pending(1).work==work)
    assert(not s:submit(1,"Veto",args) and before==s:save())
    assert(s:work_control(work).count==0 and not s:pending(2))
    assert(s:submit(1,"ChangeDefault",{}))
    assert(s:submit(1,mode,args))
    s=s:restore(s:save())
    assert(not s:pending(3-chooser) and s:pending(chooser).work==work)
    assert(s:work_control(work).controller==controller)
    assert(s:answer(chooser,s:pending(chooser),4))
    if controller==2 then
        local second=assert(s:pending(2))
        assert(second.name=="second" and not s:pending(1))
        assert(s:answer(2,second,3))
    end
    local q=assert(s:pending(controller))
    assert(q.kind=="event" and q.work==work and #q.choices==1 and q.choices[1]==jobs[controller])
    assert(s:answer(controller,q,jobs[controller]))
    local picked=s:items(s:work(work).args[1])
    assert(picked[1]==4 and picked[2]==(controller==2 and 3 or 4))
    assert(T.inspect(s,controller,work).controller==1)
    assert(s:submit(controller,"Finish",{}))
    local result=s:entry(s:position(s:events("Assigned")[1]))
    assert(result.args[1]==controller and result.args[2]==jobs[controller])
    assert(s:save()==s:replay():save())
end

local function changed()
    local s,jobs,work=start()
    assert(s:answer(1,s:pending(1),4))
    local q=s:pending(1)
    assert(q.name=="job" and s:submit(1,"Both",{work,s:event(q.id),2}))
    assert(s:pending(2).choices[1]==jobs[1])
    assert(s:answer(2,s:pending(2),jobs[1]))
    assert(s:work_state(work).status=="cancelled" and not T.inspect(s,2,work))
    assert(s:save()==s:replay():save())
end

local function departed(cancel)
    local s,jobs,work,args=start()
    assert(s:submit(1,"Both",args))
    assert(s:submit(2,"Depart",{1,jobs[1]}))
    if cancel then
        assert(s:submit(2,"Remove",{}))
        local before=s:save()
        local ok,why=s:submit(2,"Choice",{work,args[2],3})
        assert(not ok and why=="work changed" and s:save()==before)
    end
    s=s:restore(s:save())
    assert(s:answer(2,s:pending(2),4))
    if cancel then
        assert(not s:pending(2) and s:work_state(work).status=="cancelled")
    else
        assert(s:answer(2,s:pending(2),3))
        assert(s:answer(2,s:pending(2),jobs[2]))
        assert(T.inspect(s,2,work).controller==1 and s:work_control(work).controller==2)
    end
    assert(s:save()==s:replay():save())
end

local function changedEntity()
    local s=S.open(arg[1],game())
    assert(s:submit(1,"Nominate",{}))
    local offer=assert(s:pending(3))
    assert(offer.choices[1]==1 and not s:pending(1))
    assert(s:submit(3,"Control",{offer.work,s:event(offer.id),2}))
    assert(s:answer(3,s:pending(3),1))
    assert(s:work_state(offer.work).status=="cancelled" and s:save()==s:replay():save())
end

changedEntity()
departed(true)
departed(false)
scenario("Control",1,2)
scenario("Choice",2,1)
scenario("Both",2,2)
changed()
assert(not pcall(T.transfer,{authority="both",work=a.arg("work"),request=a.arg("request"),
    proc="Assign",recipient=a.arg("recipient")}))
