-- Check controller lineage on one buried operation without consulting other
-- queue histories. Copies, rollback and retirement keep independent evidence.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.strata")
local work,through=a.arg("work"),a.arg("through")
local move=a.handoff_at(work,a.actor())
local book={entities={{id=1},{id=2},{id=3}},fields={{"wins","int",0}},definitions={
    D.command("Open","",{},"event",a.enqueue(a.actor(),"Award")),
    D.procedure("Award","",{a.set(a.controller(),"wins",1)}),
    D.command("Transfer","work:event",{move}),
    D.command("Reject","work:event",{move,a.guard(false,"rollback")}),
    D.command("Copy","work:event",{},"event",a.copy_at(work)),
    D.command("Finish","work:event",{a.resolve_at(work)}),
    D.command("Retire","unit:ref",{a.retire(a.arg("unit"))}),
    D.query("Controller","work:event through:event","id",a.work_controller(work,through)),
    D.query("Change","work:event through:event","event",a.work_handoff(work,through)),
    D.query("Latest","work:event","id",a.work_controller(work)),
}}
local s=S.open(arg[1],book)
local item=assert(s:submit(1,"Open",{}))
local sibling=assert(s:submit(3,"Open",{}))
local function check(id,at,initial,now,count,change)
    local info=s:work_control(id,at)
    assert(info.initial==initial and info.controller==now and info.count==count and info.handoff==change)
    assert(s:query(1,"Controller",{id,at or 0})==now and s:query(1,"Change",{id,at or 0})==change)
    if change~=0 then
        local receipt=s:occurrence(change)
        assert(receipt.reference==id and receipt.after==now)
        if count==1 then assert(receipt.before==initial) end
    end
    if not at then assert(s:query(1,"Latest",{id})==now) end
end
check(item,nil,1,1,0,0)
assert(not pcall(s.work_control,s,sibling,item))
assert(s:submit(2,"Transfer",{item}))
local first=s:work_control(item).handoff
assert(first~=0 and s:entry(s:position(first)).kind=="handoff")
local copy=assert(s:submit(3,"Copy",{item}))
local before=s:save()
assert(not s:submit(1,"Reject",{item}) and s:save()==before)
check(item,nil,1,2,1,first)
local branch=s:fork()
assert(branch:submit(1,"Transfer",{item}) and branch:work_control(item).controller==1)
check(item,nil,1,2,1,first)
assert(s:submit(3,"Transfer",{item}))
local last=s:work_control(item).handoff
assert(last~=first and s:submit(1,"Finish",{item}) and s:get(3,"wins")==1)
assert(s:submit(1,"Finish",{copy}) and s:get(2,"wins")==1)
assert(s:submit(1,"Retire",{2}))
s=s:restore(s:save())
check(item,item,1,1,0,0)
check(item,first,1,2,1,first)
check(item,copy,1,2,1,first)
check(item,last,1,3,2,last)
check(item,nil,1,3,2,last)
check(sibling,nil,3,3,0,0)
check(copy,nil,2,2,0,0)
assert(s:save()==s:replay():save())
