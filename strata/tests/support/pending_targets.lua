-- Route approvals to specific pending shipments. A declaration and a
-- later prompt must produce the same authority on the accepting work only.
local S=require("lua.standard")
local engine=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local define=S.Symbols.define
local Depot=define("Concept","Depot")
local Delivery=define("Concept","Delivery",{identity="event"})
local jobs=S.Pending.domain(Delivery,{
    binding="Filed",params="depot:id priority:int region:int",source="depot",group="priority",filters={"region"},
})
local other=jobs:selector("OtherDelivery",{enemy=true})
local mine=jobs:selector("MyDelivery",{controller="self"})
local depots=define("Query","Depots",{result=Depot})
local depot=S.Selection.filter("DepotChoice",depots)
local Approve=define("Action","Approve")
local dispatcher=define("Query","Dispatcher")
local function intervene(graph,name,apply)
    local job=S.Targets.bind("job",other)
    return S.Targets.command(graph,define("Action",name),{targets={job},apply={apply(job)}})
end

local function book(dispose)
    local actions=S.Pending.interventions(jobs.contract,{
        participant=dispatcher,transfer="Assign",cancel="Recall",dispose=dispose,
    })
    local graph=S.Symbols.catalog()
    local from=S.Targets.bind("from",depot)
    local job=S.Targets.bind("job",other,{source=from,priority=2,region=7})
    local accept=S.Targets.command(graph,Approve,{
        targets={from,job},apply={a.emit("Approved",job)},
    })
    local pick=S.Selection.from(other,"delivery",{priority=2,source=a.ref(3),region=7})
    local selected=S.Targets.bind("job",other)
    local mixed=S.Targets.command(graph,define("Action","Mixed"),{
        queued=true,targets={from,selected},apply={a.emit("Approved",selected)},
    })
    local review=S.Targets.command(graph,define("Action","Review"),{
        apply={a.emit("Approved",pick)},
    })
    local own=S.Targets.bind("shipment",mine)
    local check=S.Targets.command(graph,define("Action","Check"),{
        targets={own},apply={a.emit("Approved",own)},
    })
    local take=intervene(graph,"Take",function(job) return actions.transfer(job,a.actor()) end)
    local recall=intervene(graph,"RecallOrder",function(job) return actions.cancel(job) end)
    return graph:compile(S.compose({
        entities={{id=1},{id=2},{id=3},{id=4}},
        definitions={
            D.query(dispatcher,"player:ref","bool",a.contains(a.list(a.ref(1),a.ref(2)),a.arg("player"))),
            D.query(depots,"","list",a.list(a.ref(4),a.ref(3))),
            D.fact("Disposed","job:event"),D.fact("Approved","job:event"),
            D.query("Top","","event",a.work_at(1)),
            D.command("File","depot:ref priority:int region:int",{
                a.let("job",a.enqueue(a.actor(),"Ship")),
                jobs.contract(a.var("job"),{priority=a.arg("priority"),region=a.arg("region"),depot=a.id(a.arg("depot"))}),
            },"event",a.var("job")),
            D.procedure("Ship","",{}),
            D.command("Other","",{},"event",a.enqueue(a.actor(),"Ship")),
        },
    },accept,review,mixed,check,actions:build(),take,recall))
end

local function control(s,first,second,withDisposal)
    local before=s:save()
    assert(not s:submit(1,"Check.play",{first}) and s:save()==before)
    assert(s:submit(1,"Take.play",{first}))
    local changed=s:inputsAt(s:events("DeliveryControlChanged")[1],"DeliveryControlChanged")
    assert(changed.work==first and changed.before==2 and changed.after==1)
    assert(changed.handoff==s:work_control(first).handoff and s:work(second).controller==2)
    assert(s:submit(1,"Check.play",{first}) and not s:submit(2,"Check.play",{first}))
    assert(not s:submit(1,"RecallOrder.play",{first}))
    assert(s:submit(2,"RecallOrder.play",{first}))
    local disposed=s:events("Disposed")
    assert(#disposed==(withDisposal and 1 or 0))
    if withDisposal then assert(s:inputsAt(disposed[1],"Disposed").job==first) end
    local stopped=s:inputsAt(s:events("DeliveryCancelled")[1],"DeliveryCancelled")
    assert(stopped.target==first and stopped.controller==1 and stopped.frozen~=0)
    assert(s:work_state(first).status=="cancelled" and s:work_state(second).status=="pending")
    assert(before~=s:save() and s:save()==s:replay():save())
end

-- Independent event inputs precede deferred entities at the command boundary.
-- Inspection restores the original declaration order for the queued work.
local function inspect(s,first)
    local schema=s:record("Targets","Action.Mixed")
    assert(schema.direct and schema.inputs[1].name=="job")
    assert(not S.Targets.submit(s,1,schema,{},{from=3}))
    assert(S.Targets.submit(s,1,schema,{},{job=first,from=3}))
    s=s:restore(s:save())
    local work=s:work(s:query(1,"Top",{}))
    local function describe(id,label) return {id=id,input=label} end
    local rows=S.Targets.inspect(s,schema,work,describe)
    assert(#rows==2 and rows[1].id==3 and rows[1].input=="from")
    assert(rows[2].input=="job" and rows[2].occurrence==first)
    local slot=schema.occurrences[1].slot
    work.args[slot]=0
    assert(#S.Targets.inspect(s,schema,work,describe)==1)
    assert(s:save()==s:replay():save())
end

local function cancellationWithDisposal(lib)
    local s=engine.open(lib,book(function(work) return {a.emit("Disposed",work)} end))
    local first=assert(s:submit(2,"File",{3,2,7}))
    local second=assert(s:submit(2,"File",{3,2,7}))
    control(s,first,second,true)
end

local function invalidDeclarations()
    local function invalid(fields)
        return not pcall(S.Pending.domain,Delivery,{params="depot:id priority:int",group="priority",filters=fields})
    end
    assert(invalid({"priority"}) and invalid({"depot"}) and invalid({"priorty"}) and invalid({region=true}))
    assert(not pcall(S.Pending.interventions,jobs.contract,{changed="Mistake"}))
    assert(not pcall(S.Pending.interventions,jobs.contract,{participant=dispatcher}))
    assert(not pcall(S.Pending.interventions,jobs.contract,{dispose=function() return {} end}))
    assert(not pcall(jobs.contract,a.opening(),{priority=1}))
    assert(not pcall(jobs.contract,a.opening(),{work=a.opening(),depot=1,priority=1}))
    assert(not pcall(S.Selection.from,other,"delivery",{priorty=2}))
end

return function(lib)
    invalidDeclarations()
    cancellationWithDisposal(lib)
    local game=book()
    local api=require("lua.standard.content").interface(game)
    assert(api.Recall and api.Assign)
    local s=engine.open(lib,game)
    local owned=s:submit(1,"File",{4,2,7})
    local low=s:submit(2,"File",{4,1,7})
    local stray=s:submit(2,"Other",{})
    local otherRegion=s:submit(2,"File",{4,2,8})
    local sameDepot=s:submit(2,"File",{3,2,8})
    local first=s:submit(2,"File",{3,2,7})
    local last=s:submit(2,"File",{3,2,7})
    local data,receipt=S.Pending.binding(s,1,jobs.contract,first)
    assert(data.depot==3 and data.priority==2 and data.work==first)
    assert(not S.Pending.binding(s,1,jobs.contract,first,first))
    assert(S.Pending.binding(s,1,jobs.contract,first,receipt).priority==2)
    inspect(s:fork(),first)
    control(s:fork(),first,last,false)
    local route=s:record("Targets",Approve.id)
    local before=s:save()
    local _,sources=S.Targets.choices(s,1,route,{},{})
    assert(#sources==1 and sources[1]==3)
    local _,pool=S.Targets.choices(s,1,route,{},{from=3})
    assert(#pool==2 and pool[1]==last and pool[2]==first)
    for _,target in ipairs({owned,low,stray,otherRegion}) do
        assert(not s:submit(1,"Approve.play",{4,target}) and s:save()==before)
    end
    assert(not s:submit(1,"Approve.play",{3,sameDepot}) and s:save()==before)
    assert(s:submit(1,"Approve.play",{3,first}))
    local work=s:work_of(s:events("Approved")[1])
    assert(s:query(1,jobs.selected.name,{work,first})==1)
    assert(s:query(1,jobs.selected.name,{work,last})==0)
    assert(s:submit(1,"Review.play",{}))
    s=s:restore(s:save())
    local ask=assert(s:pending(1))
    assert(#ask.choices==2 and not s:answer(2,ask,last))
    assert(s:answer(1,ask,last))
    local second=s:work_of(s:events("Approved")[2])
    assert(s:query(1,jobs.selected.name,{second,last})==1)
    assert(s:query(1,jobs.selected.name,{second,first})==0 and s:save()==s:replay():save())
end
