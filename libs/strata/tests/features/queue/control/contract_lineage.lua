-- Resolve copies under both queue orders. Only live operands and controllers
-- hold their subjects alive, even across suspension and rejected attempts.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local work,unit=a.arg("work"),a.arg("unit")
local function setup(order)
    local queue=S.Prefabs.queue("Jobs",{order=order})
    local params="origin:id target:ref helper:optional_ref"
    local book=S.compose({entities={{id=1},{id=2},{id=3},{id=4},{id=5},{id=6}},definitions={
        D.command("Push","",{},"event",a.enqueue(a.ref(2),"Work",a.id(a.ref(3)),a.ref(4),a.some_ref(a.ref(5)))),
        D.command("Copy","work:event",{},"event",a.copy_at(work)),
        D.command("Give","work:event refuse:bool",{
            a.handoff_at(work,a.ref(6)),a.guard(a.negate(a.arg("refuse")),"retry"),
        }),
        D.command("Retire","unit:ref",{a.retire(unit)}),
        D.command("Next","",{queue.resolve()}),
        D.command("Expire","work:event",{a.expire_at(work)}),
        D.query("Size","","int",queue.depth()),
        D.query("Active","","bool",queue.busy()),
        D.query("Latest","","event",a.last("Copy")),
        D.query("Done","work:event","event",a.work_end(work)),
        S.History.query("Deliveries","work:event",{
            event="Delivered",reduce="count",where=function(row) return a.eq(row:work(),work) end,
        }),
        D.fact("Delivered","origin:id target:ref owner:ref"),
        D.procedure("Work",params,{
            a.guard(a.work_is(a.work_of(a.anchor()),"resolving"),"missing active work"),
            a.guard(a.eq(a.prompt("agree",a.controller(),0,1),1),"declined"),
            a.emit("Delivered",a.arg("origin"),a.arg("target"),a.controller()),
        }),
    }},queue)
    return require("lua.strata").open(arg[1],book)
end

local function locked(s,id,reason)
    local before=s:save()
    local ok,why=s:submit(1,"Retire",{id})
    C.equal("retirement blocked",ok,nil)
    C.equal("specific live role",why,reason)
    C.unchanged("blocked retirement",s,before)
end

local function resolve(s,id,owner,remaining)
    local since=s:event()
    assert(s:submit(1,"Next",{}))
    s=C.recover(s)
    C.equal("holding work",s:query(1,"Size",{}),remaining)
    C.equal("queue busy",s:query(1,"Active",{}),remaining>0 and 1 or 0)
    C.equal("resolving copy",s:resolving().work,id)
    C.equal("unfinished work",s:query(1,"Done",{id}),0)
    C.equal("unfinished delivery",s:query(1,"Deliveries",{id}),0)
    local q=assert(s:pending(owner))
    local saved=s:save()
    assert(not s:answer(owner,q,0))
    C.unchanged("declined continuation",s,saved)
    assert(s:answer(owner,q,1))
    local delivered,event=C.only(s,"Delivered",since)
    C.equal("retired origin",delivered.origin,3)
    C.equal("current owner",delivered.owner,owner)
    C.equal("live target",delivered.target,4)
    C.equal("work attribution",s:query(1,"Deliveries",{id}),1)
    C.equal("delivery cause",s:work_of(event),id)
    C.equal("completion cause",s:work_of(s:query(1,"Done",{id})),id)
    return C.recover(s)
end

for _,order in ipairs({"oldest","newest"}) do
    local s=setup(order)
    local original=assert(s:submit(1,"Push",{}))
    local copy=assert(s:submit(1,"Copy",{original}))
    local child=assert(s:submit(1,"Copy",{copy}))
    C.equal("last result",s:query(1,"Latest",{}),child)
    C.command(s,1,"Give",{child,true},"retry")
    C.equal("authority rollback",s:work_control(child).count,0)
    C.command(s,1,"Give",{child,false})
    C.command(s,1,"Expire",{copy})
    C.command(s,1,"Retire",{3})
    s=C.recover(s)
    C.equal("surviving copies",s:query(1,"Size",{}),2)
    C.equal("transfer isolated",s:work_control(original).controller,2)
    C.equal("transfer count",s:work_control(child).count,1)
    locked(s,2,"entity controls pending work")
    locked(s,6,"entity controls pending work")
    locked(s,4,"pending work requires live reference")
    locked(s,5,"pending work requires live reference")
    local fifo=order=="oldest"
    s=resolve(s,fifo and original or child,fifo and 2 or 6,1)
    C.command(s,1,"Retire",{fifo and 2 or 6})
    locked(s,5,"pending work requires live reference")
    s=resolve(s,fifo and child or original,fifo and 6 or 2,0)
    for _,id in ipairs({4,5,fifo and 6 or 2}) do C.command(s,1,"Retire",{id}) end
    s=C.recover(s)
    C.equal("past controller",s:work_control(child).controller,6)
    local before=s:save()
    assert(not s:submit(6,"Push",{}))
    C.equal("retired actor",s:diagnostic().code,"input.actor")
    C.unchanged("retired admission",s,before)
end
