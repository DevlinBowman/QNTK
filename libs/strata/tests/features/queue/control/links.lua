-- Revoke a source's pending instances through unrelated work, leaving independent grants and controllers intact.
local a = require("lua.author")
local D = require("lua.standard.definition")
local S = require("lua.strata")
local x,y = a.ref(1),a.ref(2)
local who = a.arg("who")
local spec = {
    entities={{id=1},{id=2},{id=3}},fields={{"n","int",0}},
    definitions={
        D.procedure("Credit","n:int",{a.set(a.controller(),"n",a.arg("n"))}),
        D.command("Stack","",{
            a.queue(x,"Credit",7),a.link(y),a.copy(),a.handoff(a.ref(3)),
            a.queue(x,"Credit",4),a.link(a.ref(3)),a.queue(x,"Credit",1),
        }),
        D.command("Drop","who:ref",{a.retire(who)}),
        D.command("Revoke","who:ref fail:bool",{
            a.each(a.linked(),"subject",{
                a.when(a.eq(who,a.var("subject")),{a.withdraw(who)}),
            }),
            a.retire(who),a.guard(a.negate(a.arg("fail")),"late failure"),
        }),
        D.command("Next","",{a.resolve()}),
        D.query("Sources","","event_list",a.linked_work(a.list(y,a.ref(3),y))),
        D.query("For","who:ref","event_list",a.linked_work(a.list(who))),
        D.query("Source","work:event","ref",a.linked_source(a.arg("work"))),
        D.command("Exact","work:event who:ref",{},"int",a.withdraw_at(a.arg("work"),who)),
        D.command("Cancel","work:event",{a.cancel_at(a.arg("work"))}),
        D.query("Count","","int",a.queued()),
    },
}
local s=S.open(arg[1],spec)
assert(s:submit(1,"Stack",{}))
local function linked(session,id)
    return session:query_items(1,"For",{id})
end
local function addressed(s)
    local all=s:query_items(1,"Sources",{})
    local pair=linked(s,2)
    assert(#all==3 and #pair==2 and pair[1]==all[2] and pair[2]==all[3])
    assert(s:query(1,"Source",{all[1]})==3 and s:query(1,"Source",{all[2]})==2)
    local before=s:save()
    assert(not s:submit(1,"Exact",{all[1],2}) and before==s:save())
    assert(s:submit(1,"Exact",{pair[2],2})==1)
    assert(s:work_state(pair[2]).status=="withdrawn" and linked(s,2)[1]==pair[1])
    assert(s:submit(1,"Cancel",{pair[1]}) and #linked(s,2)==0)
    assert(s:submit(1,"Next",{}) and s:submit(1,"Next",{}) and #linked(s,3)==0)
    assert(s:save()==s:replay():save())
end
addressed(s:fork())
local initial=s:save()
s=s:restore(initial)
assert(not s:submit(1,"Drop",{2}) and not s:submit(1,"Revoke",{2,true}))
assert(s:save()==initial and s:query(1,"Count",{})==4 and #linked(s,2)==2)
addressed(s:fork())
assert(s:submit(1,"Revoke",{2,false}) and s:query(1,"Count",{})==2)
local removed={}
for i=1,s:size() do
    local e=s:entry(i)
    if e.kind=="withdraw" then
        assert(e.subject==2 and e.args[1]==7)
        removed[#removed+1]=s:entry(e.reference).kind
    end
end
assert(table.concat(removed,",")=="copy,enqueue")
assert(s:submit(1,"Next",{}) and s:get(1,"n")==1)
assert(s:submit(1,"Next",{}) and s:get(1,"n")==4)
assert(s:save()==s:replay():save())
