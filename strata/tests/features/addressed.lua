-- Address a buried copy while another sits on top. Prove that stale, ill-typed and
-- lifetime-invalid edits fail without changing the pending order or replay results.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.strata")
local work,who=a.arg("work"),a.arg("target")
local function delivery(name,n)
    return D.procedure(name,"target:ref",{a.set(who,"count",a.add(a.get(who,"count"),n))})
end
local book={entities={{id=1},{id=2},{id=3}},fields={{"count","int",0}},definitions={
    delivery("Give",1),delivery("Double",2),
    D.command("Push","",{},"event",a.enqueue(a.actor(),"Give",a.ref(2))),
    D.command("Copy","work:event",{},"event",a.copy_at(work)),
    D.command("Change","work:event",{
        a.retarget_at(work,"Give","target",a.ref(3)),a.handoff_at(work,a.ref(2)),
        a.rewrite_at(work,"Give","Double"),
    }),
    D.command("Cancel","work:event",{a.cancel_at(work)}),
    D.command("Settle","work:event",{a.resolve_at(work)}),
    D.command("Retire","target:ref",{a.retire(who)}),
    D.query("At","depth:int","event",a.work_at(a.arg("depth"))),
    D.query("Exists","work:event","bool",a.has_work(work)),
    D.query("IsDouble","work:event","bool",a.matching_at(work,"Double")),
    D.query("Target","work:event","ref",a.pending_at(work,"Double","target")),
    D.query("Owner","work:event","ref",a.owner_at(work)),
}}
local s=S.open(arg[1],book)
local original=assert(s:submit(1,"Push",{}))
local first=assert(s:submit(1,"Copy",{original}))
local second=assert(s:submit(1,"Copy",{original}))
assert(first~=second and s:query(1,"At",{1})==second and s:query(1,"At",{3})==original)
s=s:restore(s:save())
assert(s:submit(1,"Change",{first}) and s:query(1,"At",{1})==second)
assert(s:query(1,"IsDouble",{first})==1 and s:query(1,"IsDouble",{second})==0)
assert(s:query(1,"Target",{first})==3 and s:query(1,"Owner",{first})==2)
local before=s:save()
assert(not s:submit(1,"Retire",{3}) and not s:submit(1,"Retire",{1}) and s:save()==before)
local info=s:work(first)
assert(info.name=="Double" and info.depth==2 and info.controller==2 and info.args[1]==3)
info.args[1]=1
assert(s:work(first).args[1]==3)
assert(s:submit(1,"Settle",{first}) and s:get(3,"count")==2)
assert(not pcall(s.work,s,first))
assert(s:query(1,"Exists",{first})==0 and s:query(1,"At",{2})==original)
before=s:save()
assert(not s:submit(1,"Cancel",{first}) and not s:submit(1,"Copy",{0}) and s:save()==before)
assert(s:submit(1,"Cancel",{original}) and s:submit(1,"Settle",{second}))
assert(s:get(2,"count")==1 and s:query(1,"At",{1})==0)
assert(s:submit(1,"Retire",{3}) and s:save()==s:replay():save())
table.insert(book.definitions,D.query("Bad","work:event","event",a.copy_at(work)))
assert(not pcall(S.open,arg[1],book))
book.definitions[#book.definitions]=D.command("Bad","work:int",{a.cancel_at(work)})
assert(not pcall(S.open,arg[1],book))
