-- Vary order, accumulation and consent without changing queue operations.
-- A child window and an intervening edit each bound what passes authorize.
local engine=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local P=require("lua.standard").Priority
local x,y,root=a.ref(1),a.ref(2),a.ref(3)
local target,n=a.arg("target"),a.arg("n")
local args="target:ref n:int"
local top=a.work_at(1)
local function add(proc)
    return {a.queue(a.actor(),proc,target,n),a.invoke("Round.respond")}
end
local function command(proc)
    return D.command("Add"..proc,args,{a.guard(a.invoke("Round.canDeclare"),"closed"),unpack(add(proc))})
end
local function mark()
    return a.set(root,"value",a.add(a.mul(10,a.get(root,"value")),n))
end
local function open(resolution,responders,accumulate)
    local w=P.windows("Window",{scope=root})
    local cycle=P.define("Round",{
        scope=root,first=1,participants=a.list(x,y),windows=w,resolution=resolution,
        responders=responders,accumulate=accumulate,drained={a.emit("Drained")},
    })
    local game={
        entities={{id=1},{id=2},{id=3}},fields={{"value","int",0},{"intervene","bool",false}},
        definitions={
            D.query("Depth","","int",a.queued()),D.query("Revision","","event",a.queue_revision()),
            D.query("Work","depth:int","event",a.work_at(a.arg("depth"))),
            D.fact("Drained",""),D.fact("Boundary",""),
            D.procedure("Job",args,{mark()}),D.procedure("Rush",args,{mark()}),
            D.procedure("Ask",args,{a.discard(a.prompt("continue",x,0,1)),mark()}),
            D.procedure("Child",args,{
                mark(),a.invoke(w.enter,a.publish("Boundary")),a.queue(x,"Job",x,8),a.invoke("Round.respond"),
            }),
            D.procedure("Instant",args,{
                a.invoke(w.enter,a.publish("Boundary")),a.queue(y,"Job",y,9),
                a.invoke("Round.respond"),a.resolve(),
            }),
            command("Instant"),
            D.procedure("Drop",args,{a.cancel()}),command("Drop"),
            D.procedure("Pull",args,{a.withdraw(x)}),command("Pull"),
            D.command("Linked",args,{a.queue(x,"Job",target,n),a.link(x),a.invoke("Round.respond")}),
            D.query("LastRemoved","","event",a.removed_work(a.queue_removal())),
            D.procedure("Edit",args,{mark(),a.retarget_at(top,"Job","n",7)}),
            D.procedure("Take",args,{a.handoff_at(top,a.controller())}),
            command("Take"),command("Job"),command("Rush"),command("Child"),command("Ask"),command("Edit"),
            D.command("Nest",args,{a.invoke(w.enter,a.publish("Boundary")),unpack(add("Job"))}),
            D.command("Replace","",{a.rewrite("Job","Rush")}),
            D.command("Transfer","",{a.handoff(x)}),
            D.command("Change","work:event",{a.retarget_at(a.arg("work"),"Job","n",6)}),
            D.command("Abort","",{a.retarget("Job","n",9),a.guard(false,"rejected")}),
            D.command("Arm","",{a.set(root,"intervene",true)}),
        },
        rules={D.rule("after","OnFinal","Round.PassRecorded",{
            a.when(a.both(a.get(root,"intervene"),a.eq(a.arg("count"),2)),{
                a.set(root,"intervene",false),a.retarget("Job","n",5),
            }),
        })},
    }
    return engine.open(arg[1],D.compose(game,cycle,w.library))
end

local function pass(s,player)
    assert(s:query(player,"Round.canPass",{})==1)
    assert(s:submit(player,"Round.pass",{}))
end
local function agree(s)
    local first=s:get(3,"Round.holder")
    pass(s,first)
    pass(s,3-first)
end
local function pair(config,second)
    local s=open(config)
    assert(s:submit(1,"AddJob",{1,1}) and s:submit(2,second or "AddJob",{2,2}))
    return s
end

local function consent()
    local s=pair({mode="all"})
    pass(s,1)
    local old=s:query(1,"Revision",{})
    local before=s:save()
    assert(not s:submit(2,"Abort",{}) and s:save()==before and s:query(1,"Revision",{})==old)
    local base=s:restore(before)
    pass(base,2)
    assert(base:get(3,"value")==21)
    for _,name in ipairs({"Change","Transfer","Replace"}) do
        local b=s:fork()
        local args=name=="Change" and {b:query(1,"Work",{2})} or {}
        assert(b:submit(2,name,args) and old~=b:query(1,"Revision",{}))
        b=b:restore(b:save())
        pass(b,2)
        assert(b:get(3,"value")==0 and b:query(1,"Depth",{})==2)
        pass(b,1)
        assert(b:get(3,"value")== (name=="Change" and 26 or 21))
        assert(b:save()==b:replay():save())
    end
    assert(s:submit(2,"Arm",{}))
    pass(s,2)
    assert(s:get(3,"value")==0)
    agree(s)
    assert(s:get(3,"value")==51)
end

local function ordering()
    local s=pair({order="oldest",mode="all"})
    assert(s:query(1,"Round.nextWork",{})==s:query(1,"Work",{2}))
    agree(s)
    assert(s:get(3,"value")==12 and #s:events("Drained")==1)
    local ranked=pair({tiers={{"Job"},{"Rush"}},tie="newest",mode="all",
        cancelWhen=function(work) return a.matching_at(work,"Rush") end},"AddRush")
    local rush=ranked:query(1,"Work",{1})
    assert(ranked:query(1,"Round.nextWork",{})~=rush)
    agree(ranked)
    assert(ranked:get(3,"value")==1 and ranked:work_state(rush).status=="cancelled")
    local limited=pair({mode="all",limit=1})
    pass(limited,1)
    local before=limited:save()
    local ok,why=limited:submit(2,"Round.pass",{})
    assert(not ok and why:find("stabilization budget exhausted",1,true) and limited:save()==before)
end

local function boundary()
    local s=pair({order="oldest",mode="all"})
    assert(s:submit(1,"Nest",{1,3}))
    agree(s)
    assert(s:get(3,"value")==3 and s:query(1,"Round.nextWork",{})==0)
    agree(s)
    assert(s:get(3,"Window.depth")==0 and s:get(3,"value")==3)
    agree(s)
    assert(s:get(3,"value")==312)
    for _,op in ipairs({"AddChild","AddEdit"}) do
        local b=pair({mode="all"},op)
        agree(b)
        assert(b:get(3,"value")==2)
        agree(b)
        assert(b:get(3,"value")== (op=="AddChild" and 28 or 27))
    end
    local paused=pair({mode="all"},"AddAsk")
    agree(paused)
    paused=paused:restore(paused:save())
    assert(paused:answer(1,paused:pending(1),1))
    assert(paused:get(3,"value")==21 and paused:save()==paused:replay():save())
end

local function suspended()
    local oldest=open({controllerAt="removal",publishOnRemoval=true,order="oldest"})
    assert(oldest:submit(1,"AddAsk",{1,1}) and oldest:submit(2,"AddJob",{2,2}))
    agree(oldest)
    assert(oldest:get(3,"Round.holder")==1 and oldest:answer(1,oldest:pending(1),1))
    assert(oldest:get(3,"Round.holder")==1 and oldest:save()==oldest:replay():save())
    for _,early in ipairs({false,true}) do
        local s=pair({controllerAt="removal",publishOnRemoval=early},"AddAsk")
        agree(s)
        s=s:restore(s:save())
        assert(s:get(3,"Round.holder")==(early and 2 or 1))
        assert(s:query(1,"Round.canPass",{})==0 and s:query(2,"Round.canPass",{})==0)
        assert(s:answer(1,s:pending(1),1))
        assert(s:get(3,"Round.holder")==2 and s:save()==s:replay():save())
    end
end
suspended()

local function drainedChild()
    local s=open({mode="one"})
    assert(s:submit(1,"AddInstant",{1,2}))
    agree(s)
    assert(s:get(3,"value")==9 and s:query(1,"Depth",{})==0)
    assert(#s:events("Drained")==1 and s:get(3,"Round.holder")==1)
    assert(not s:submit(2,"Round.pass",{}))
    agree(s)
    assert(#s:events("WindowClosed")==1 and s:save()==s:replay():save())
end

local function drained_by_response()
    for _,at in ipairs({"removal","settlement"}) do
        for _,action in ipairs({"AddDrop","AddPull"}) do
            local s=open({controllerAt=at})
            assert(s:query(1,"LastRemoved",{})==0)
            assert(s:submit(1,"Linked",{1,1}))
            local bottom=s:query(1,"Work",{1})
            assert(s:submit(2,action,{2,2}))
            agree(s)
            s=s:restore(s:save())
            assert(s:query(1,"LastRemoved",{})==bottom)
            assert(s:get(3,"Round.holder")==(at=="removal" and 2 or 1))
            assert(s:save()==s:replay():save())
        end
    end
end
drained_by_response()

local function authority()
    for _,at in ipairs({"settlement","removal"}) do
        local s=pair({controllerAt=at},"AddTake")
        local work=s:query(1,"Work",{2})
        assert(s:record("Priority","Round").controllerAt==at)
        agree(s)
        assert(s:work_control(work).controller==2)
        assert(s:get(3,"Round.holder")==(at=="removal" and 2 or 1))
        s=s:restore(s:save())
        agree(s)
        assert(s:get(3,"value")==1 and s:save()==s:replay():save())
    end
    assert(not pcall(open,{controllerAt="unsupported"}))
end

local function restricted()
    local function targeted(work)
        local who=a.pending_at(work,"Job","target")
        return a.list(who,who,root)
    end
    local s=open({mode="all"},targeted,false)
    assert(s:submit(1,"AddJob",{2,1}))
    assert(table.concat(s:query_items(1,"Round.order",{}),",")=="2")
    local before=s:save()
    assert(s:query(2,"Round.canDeclare",{})==0 and not s:submit(2,"AddJob",{1,2}))
    assert(not s:submit(1,"Round.pass",{}) and s:save()==before)
    pass(s,2)
    assert(s:get(3,"value")==1)
    local b=open({mode="all"},targeted)
    assert(b:submit(1,"AddJob",{2,1}) and b:submit(2,"AddJob",{1,2}))
    pass(b,1)
    assert(b:get(3,"value")==2)
    pass(b,2)
    assert(b:get(3,"value")==21 and b:save()==b:replay():save())
end
consent()
ordering()
drainedChild()
authority()
boundary()
restricted()
