-- Delayed work follows occurrences of its own subject and carries the exact
-- registration and boundary. Reentrant delivery must neither lose nor double a tick.
local engine=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local T=S.Timing
local x,y=a.ref(1),a.ref(2)
local who=a.arg("who")
local move=S.Symbols.define("Fact","Move")
local function book(extra,limit)
    local timer=S.Time.schedule("Pulse",{event=move,key="who",interval=2,limit=limit})
    local after=S.Time.schedule("After",{event="Tick"})
    assert(not timer.enqueue and not timer.allowed.enqueue and not timer.enqueued)
    local profile=T.define{activation=T.Event,execution=T.Queued,interruption=T.Open,ordering=T.Stable}
    local start=timer.start(who,a.arg("delay"),a.arg("uses"))
    local rules={D.rule("after","QueueDelivery",timer.fired,{
        T.admit(profile,{controller=a.arg("subject"),proc="Give",args={a.arg("origin"),a.arg("boundary")}}),
    })}
    for _,rule in ipairs(extra or {}) do rules[#rules+1]=rule end
    return D.compose({
        fields={{"points","int",0}},entities={{id=1},{id=2}},
        definitions={
            D.fact(move,"who:ref"),D.fact("Tick",""),
            D.command("Arm","who:ref delay:int uses:int",{start}),
            D.query("CanArm","who:ref","bool",timer.allowed.start(who,1,1)),
            D.query("CanCancel","who:ref","bool",timer.allowed.cancel(who)),
            D.query("Wait","who:ref","int",timer.remaining(who)),
            D.command("Reset","who:ref",{a.batch(timer.clear(who))}),
            D.command("Cancel","who:ref",{timer.cancel(who)}),
            D.command("Go","who:ref",{a.emit(move,who)}),
            D.command("Next","",{a.resolve()}),
            D.query("Top","","event",a.work_at(1)),
            D.procedure("Give","origin:event boundary:event",{
                a.set(a.controller(),"points",a.add(a.get(a.controller(),"points"),1)),
            }),
            D.command("Global","",{after.start(x,1,1),after.start(y,1,0)}),
            D.command("Advance","",{a.emit("Tick")}),
        },
        rules=rules,
    },timer,after)
end

local function delayed()
    local s=engine.open(arg[1],book())
    local reset=s:fork()
    assert(reset:submit(1,"Arm",{2,1,2}) and reset:submit(1,"Reset",{2}))
    assert(reset:query(1,"CanCancel",{2})==0 and reset:submit(2,"Go",{2}))
    assert(reset:query(1,"Top",{})==0 and reset:save()==reset:replay():save())
    assert(s:record("Schedule","Pulse").signal=="Move")
    assert(s:query(1,"CanArm",{1})==1 and s:query(1,"CanCancel",{1})==0 and s:query(1,"Wait",{1})==0)
    assert(s:record("Schedule","Pulse").key=="who")
    assert(not s:submit(1,"Arm",{1,0,1}) and not s:submit(1,"Arm",{1,1,-1}))
    assert(s:submit(1,"Arm",{1,2,2}))
    local before=s:save()
    assert(s:probe(1,{{command="Go",args={1}}})[1].ok and s:save()==before)
    for _,id in ipairs({2,1,2}) do assert(s:submit(id,"Go",{id})) end
    assert(s:query(1,"Pulse.remaining",{1})==1 and #s:events("Pulse.fired")==0)
    s=s:restore(s:save())
    assert(s:submit(2,"Go",{1}))
    local trigger=s:query(1,"Top",{})
    local work=s:work(trigger)
    local cause=s:entry(s:position(work.args[1]))
    assert(work.controller==1 and cause.name=="Pulse.start" and cause.kind=="begin")
    assert(work.args[2]==s:events("Move")[4] and s:query(1,"Pulse.remaining",{1})==2)
    local b=s:fork()
    assert(b:submit(1,"Cancel",{1}) and #b:events("Pulse.cancelled")==1)
    assert(b:submit(1,"Go",{1}) and b:submit(1,"Go",{1}) and #b:events("Pulse.fired")==1)
    assert(b:work_state(trigger).status=="pending" and b:submit(1,"Next",{}) and b:get(1,"points")==1)
    assert(s:submit(1,"Next",{}) and s:submit(1,"Go",{1}) and s:submit(1,"Go",{1}))
    assert(s:query(1,"Pulse.active",{1})==0 and #s:events("Pulse.fired")==2)
    assert(s:submit(1,"Next",{}) and s:get(1,"points")==2 and s:save()==s:replay():save())
end

local function nested()
    local ahead=D.rule("after","Again","Move",{
        a.when(a.eq(a.event_count("Move"),1),{a.emit(move,who),a.emit(move,who)}),
    })
    local s=engine.open(arg[1],book({ahead}))
    assert(s:submit(1,"Arm",{1,1,3}) and s:submit(1,"Go",{1}))
    local shots,moves=s:events("Pulse.fired"),s:events("Move")
    assert(#shots==2 and s:query(1,"Pulse.remaining",{1})==2)
    for i,shot in ipairs(shots) do assert(s:entry(s:position(shot)).args[2]==moves[2*i-1]) end
    local limited=engine.open(arg[1],book({ahead},1))
    assert(limited:submit(1,"Arm",{1,1,3}))
    local before=limited:save()
    local ok,why=limited:submit(1,"Go",{1})
    assert(not ok and why:find("stabilization budget exhausted",1,true) and before==limited:save())
end

local function renewal()
    local first=D.rule("after","Renew","After.fired",{
        a.when(a.eq(a.arg("subject"),x),{
            a.invoke("After.start",x,3,1),
            a.guard(a.eq(a.prompt("renew",x,0,1),1),"refused"),
            a.invoke("After.cancel",y),
        }),
    })
    local s=engine.open(arg[1],book({first}))
    assert(s:submit(1,"Global",{}) and s:submit(1,"Advance",{}))
    s=s:restore(s:save())
    local before=s:save()
    assert(not s:answer(1,s:pending(1),0) and s:save()==before)
    assert(s:answer(1,s:pending(1),1))
    assert(#s:events("After.fired")==1 and s:query(1,"After.remaining",{1})==3)
    assert(s:query(1,"After.active",{2})==0 and s:save()==s:replay():save())
    local b=engine.open(arg[1],book())
    assert(b:submit(1,"Global",{}))
    for i=1,3 do assert(b:submit(1,"Advance",{})) end
    assert(#b:events("After.fired")==4 and b:query(1,"After.active",{2})==1)
end
delayed()
nested()
renewal()
