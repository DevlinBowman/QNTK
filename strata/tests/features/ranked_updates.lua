-- Selection follows speculative and committed edits to buried work. Restoration rebuilds the same index.
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local S=require("lua.strata")
local a=require("lua.author")
local w=a.arg("work")
local book=D.compose({entities={{id=1}},definitions={
    D.procedure("Ordinary","",{}),D.procedure("Priority","",{}),D.procedure("Unknown","",{}),
    D.command("Start","",{},"event",a.enqueue(a.actor(),"Ordinary")),
    D.command("Copy","work:event",{},"event",a.copy_at(w)),
    D.command("Promote","work:event",{a.rewrite_at(w,"Ordinary","Priority")}),
    D.command("Rejected","work:event",{a.rewrite_at(w,"Ordinary","Unknown"),a.guard(false,"reject")}),
    D.command("Break","work:event",{a.rewrite_at(w,"Ordinary","Unknown")}),
    D.command("Drop","work:event",{a.cancel_at(w)}),
    D.command("Next","",{a.invoke("Settle")}),
}},R.resolution("Settle",{tiers={{"Priority"},{"Ordinary"}},tie="newest"}))
local s=S.open(arg[1],book)
local function nextWork(branch) return branch:query(1,"Settle.next",{}) end
local first=assert(s:submit(1,"Start",{}))
local second=assert(s:submit(1,"Start",{}))
local saved=s:save()
assert(s:probe(1,{{command="Promote",args={first}}})[1].ok and nextWork(s)==second)
assert(not s:submit(1,"Rejected",{first}) and nextWork(s)==second and s:save()==saved)
assert(s:submit(1,"Promote",{first}) and nextWork(s)==first)
local copy=assert(s:submit(1,"Copy",{first}))
assert(nextWork(s)==copy and nextWork(s:restore(s:save()))==copy)
local branch=s:fork()
assert(branch:submit(1,"Break",{second}))
local ok,why=branch:submit(1,"Next",{})
assert(not ok and why=="Settle.unranked")
assert(branch:submit(1,"Drop",{second}) and nextWork(branch)==copy)
assert(s:submit(1,"Next",{}) and nextWork(s)==first)
assert(s:submit(1,"Drop",{first}) and nextWork(s)==second and s:replay():save()==s:save())
