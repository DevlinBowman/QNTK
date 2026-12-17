-- Retain the rejected identity for committed work, but never leak a handle
-- created by a failed transaction that another command might later reuse.
local a=require("lua.author")
local D=require("lua.standard.definition")
local engine=require("lua.strata")
local work=a.arg("work")
local s=engine.open(arg[1],{entities={{id=1}},definitions={
    D.procedure("Job","",{}),
    D.query("Pending","","event_list",a.work_items()),
    D.command("Pick","",{a.emit("Picked",a.offer_event("job",a.actor(),a.work_items()))}),
    D.fact("Picked","job:event"),
    D.command("EntityList","items:list",{}),
    D.interrupt("Remove","work:event",{a.cancel_at(work)}),
    D.procedure("Reject","work:event",{a.guard(false,"refused","work")}),
    D.command("Try","",{a.invoke("Reject",a.enqueue(a.actor(),"Job"))}),
    D.command("Start","",{},"event",a.enqueue(a.actor(),"Job")),
    D.command("Cancel","work:event",{a.guard(a.has_work(work),"gone","work"),a.cancel_at(work)}),
    D.query("Live","work:event","bool",a.test(a.has_work(work),"gone","work")),
}})
local before=s:save()
local result,reason,rejected=s:submit(1,"Try",{})
assert(not result and reason=="refused" and rejected.parameter=="work")
assert(rejected.requested==0 and rejected.effective==0 and s:save()==before)
local id=assert(s:submit(1,"Start",{}))
assert(s:submit(1,"Cancel",{id}))
local probe=s:probe(1,{{query="Live",args={id}},{command="Cancel",args={id}}})
for _,signal in ipairs(probe) do
    assert(not signal.ok and signal.parameter=="work" and signal.reason=="gone")
    assert(signal.requested==id and signal.effective==id)
end

local older=assert(s:submit(1,"Start",{}))
local newer=assert(s:submit(1,"Start",{}))
local items=s:query_items(1,"Pending",{})
assert(items[1]==newer and items[2]==older and s:projection_kind("Pending",true)=="event_list")
local pending=s:query(1,"Pending",{})
assert(#pending==2 and pending[1]==newer and pending[2]==older)
pending[1]=older
assert(items[1]==newer and s:query(1,"Pending",{})[1]==newer)
assert(s:submit(1,"Pick",{}))
local offer=s:pending(1)
assert(offer.kind=="event" and offer.choices[2]==older and not s:answer(1,offer,id))
local handle=s:entry(offer.id).args[4]
assert(s:submit(1,"Remove",{older}))
s=s:restore(s:save())
assert(s:answer(1,s:pending(1),older))
assert(s:entry(s:position(s:events("Picked")[1])).args[1]==older)
assert(not s:submit(1,"EntityList",{handle}) and s:save()==s:replay():save())
