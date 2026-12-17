-- A reviewer chooses one pending delivery by occurrence. A delayed answer
-- cannot drift onto a replacement delivery, even if the queue looks identical.
local engine=require("lua.strata")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local item=a.arg("item")
local review=S.Selection.define("DeliveryPick",{
    kind="work",chooser=a.controller(),public=true,prompt="delivery",
    matches=function(work) return a.eq(a.owner_at(work),a.ref(2)) end,
})
local spec=S.compose({
    entities={{id=1},{id=2},{id=3}},
    definitions={
        D.command("Send","",{},"event",a.enqueue(a.actor(),"Delivery")),
        D.command("Start","",{},"event",a.enqueue(a.actor(),"Review")),
        D.command("Run","",{a.resolve()}),
        D.procedure("Delivery","",{}),
        D.procedure("Review","",S.Timing.resolve{
            effect="Decide",apply={a.invoke("Decide")},failed={a.emit("Missed")},invalid={},
        }),
        D.ability("Decide","",{a.invoke("Approve",a.invoke("DeliveryPick"))}),
        D.export(D.procedure("Approve","item:event",{a.emit("Approved",item)})),
        D.fact("Approved","item:event"),D.fact("Missed",""),
        D.interrupt("Delegate","",{a.transfer(a.ref(3))}),
        D.interrupt("Replace","item:event",{a.cancel_at(item)},"event",a.enqueue(a.ref(2),"Delivery")),
        D.interrupt("Reassign","item:event",{a.handoff_at(item,a.ref(1))}),
        D.interrupt("Add","",{},"event",a.enqueue(a.ref(2),"Delivery")),
    },
},review)
local bad={entities={{id=1}},definitions={D.query("Invalid","","event_list",a.work_items("unknown"))}}
assert(not pcall(engine.open,arg[1],bad))
local base=engine.open(arg[1],spec)
local meta=base:record("Selection","DeliveryPick")
local function run(s)
    local work=assert(s:submit(1,"Start",{}))
    assert(s:submit(2,"Run",{}))
    return work
end
local function failed(s,work)
    assert(s:work_state(work).status=="failed" and #s:events("Missed")==1)
    assert(not s:pending(1) and #s:events("Approved")==0 and s:query(1,meta.latest,{work})==0)
    assert(s:save()==s:replay():save())
end
local empty=base:fork()
failed(empty,run(empty))
local first=assert(base:submit(2,"Send",{}))
local second=assert(base:submit(2,"Send",{}))
local other=assert(base:submit(1,"Send",{}))
local saved=base:save()
local offered=base:query_items(1,meta.candidates,{})
assert(#offered==2 and offered[1]==second and offered[2]==first and saved==base:save())
local work=run(base)
local q=assert(base:pending(1))
assert(q.kind=="event" and q.choices[2]==first and not base:pending(2))
for _,action in ipairs({"Replace","Reassign"}) do
    local s=base:fork()
    local changed=assert(s:submit(2,action,{first}))
    s=s:restore(s:save())
    local ask=assert(s:pending(1))
    assert(ask.id==q.id and ask.choices[2]==first)
    if action=="Replace" then assert(changed~=first and not s:answer(1,ask,changed)) end
    assert(s:answer(1,ask,first))
    failed(s,work)
end
assert(base:submit(1,"Delegate",{}))
local new=assert(base:submit(2,"Add",{}))
base=base:restore(base:save())
local ask=assert(base:pending(3))
saved=base:save()
assert(not base:answer(1,ask,first) and not base:answer(3,ask,new) and not base:answer(3,ask,other))
assert(saved==base:save() and base:answer(3,ask,first))
local receipt=base:query(1,meta.latest,{work})
local row=base:entry(base:position(receipt))
assert(row.args[1]==work and row.args[2]==1 and row.args[3]==first)
assert(base:entry(base:position(base:events("Approved")[1])).args[1]==first)
assert(base:work_state(work).status=="resolved" and base:save()==base:replay():save())

require("tests.support.pending_targets")(arg[1])
