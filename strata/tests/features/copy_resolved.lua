-- Copy the actual resolved definition through a rewrite. Replacing a retired
-- target must occur before validation and must leave sibling copies intact.
local a=require("lua.author")
local D=require("lua.standard.definition")
local work=a.arg("work")
local function delivery(name)
    return D.procedure(name,"who:ref n:int",{a.emit("Got",a.controller(),a.arg("who"),a.arg("n"))})
end
local book={entities={{id=1},{id=2},{id=3}},definitions={
    delivery("Book"),delivery("Deliver"),
    D.fact("Got","controller:ref who:ref n:int"),
    D.command("Fail","",{},"event",a.enqueue(a.actor(),"Missing")),
    D.ability("Missing","",{a.require_available(false,"unavailable")}),
    D.command("Add","",{},"event",a.enqueue(a.actor(),"Book",a.ref(3),2)),
    D.command("Change","",{
        a.rewrite("Book","Deliver"),a.retarget("Deliver","n",7),a.handoff(a.ref(2)),
    }),
    D.command("Remove","",{a.retire(a.ref(3))}),
    D.command("Resolve","",{a.resolve()}),D.command("Discard","",{a.cancel()}),
    D.command("Live","work:event",{},"event",a.copy_pending(work,a.actor())),
    D.command("Cancelled","work:event",{},"event",a.copy_cancelled(work,a.actor())),
    D.command("Duplicate","work:event",{},"event",a.copy_resolved(work,a.actor())),
    D.command("OldDefinition","work:event",{},"event",a.copy_resolved(work,a.actor(),"Book","who",a.actor())),
    D.command("NewTarget","work:event",{},"event",a.copy_resolved(work,a.actor(),"Deliver","who",a.actor())),
    D.query("From","work:event","event",a.copied_from(work)),
    D.query("Related","event:event work:event","bool",a.caused_by(a.arg("event"),work)),
}}
local s=require("lua.strata").open(arg[1],book)
local id=assert(s:submit(1,"Add",{}))
assert(s:query(1,"From",{id})==0 and not s:submit(1,"Duplicate",{id}))
local failed=s:fork()
local invalid=assert(failed:submit(1,"Fail",{}))
assert(failed:submit(1,"Resolve",{}) and failed:work_state(invalid).status=="failed")
assert(not failed:submit(1,"Duplicate",{invalid}))
local cancelled=s:fork()
assert(cancelled:submit(1,"Discard",{}) and not cancelled:submit(1,"Duplicate",{id}))
assert(not s:submit(1,"Cancelled",{id}) and not cancelled:submit(1,"Live",{id}))
local frozen=assert(cancelled:submit(2,"Cancelled",{id}))
assert(cancelled:work(frozen).controller==2 and cancelled:query(1,"From",{frozen})==id)
assert(s:submit(1,"Change",{}))
local pending=s:fork()
local live=assert(pending:submit(1,"Live",{id}))
assert(pending:work(live).controller==1 and pending:work(live).args[2]==7 and pending:work(id).controller==2)
assert(s:submit(1,"Resolve",{}) and not s:submit(1,"Cancelled",{id}) and not s:submit(1,"Live",{id}))
local before=s:save()
assert(not s:submit(1,"OldDefinition",{id}) and s:save()==before)
local direct=s:fork()
local plain=assert(direct:submit(1,"Duplicate",{id}))
local item=direct:work(plain)
assert(item.name=="Deliver" and item.controller==1 and item.args[1]==3 and item.args[2]==7)
assert(s:submit(1,"Remove",{}))
before=s:save()
assert(not s:submit(1,"Duplicate",{id}) and s:save()==before)
local left=assert(s:submit(1,"NewTarget",{id}))
local right=assert(s:submit(2,"NewTarget",{id}))
assert(s:work(left).args[1]==1 and s:work(right).args[1]==2)
s=s:restore(s:save())
for _,copy in ipairs({right,left}) do
    assert(s:query(1,"From",{copy})==id and s:submit(1,"Resolve",{}))
    local got=s:events("Got")
    assert(s:work_of(got[#got])==copy and s:query(1,"Related",{got[#got],id})==1)
end
assert(s:save()==s:replay():save())

require("tests.support.copy_plan")(arg[1])
