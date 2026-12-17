-- Exercise the shared priority selector across an event cutoff. Rewriting
-- keeps the old position, while a copy enters at the newest position.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local plan=require("lua.standard.resolution.plan")
local work=a.arg("work")
local definitions={
    D.fact("Cut",""),D.command("Boundary","",{},"event",a.publish("Cut")),
    D.command("Copy","work:event",{},"event",a.copy_at(work)),
    D.command("Promote","work:event",{a.rewrite_at(work,"A","C")}),
    D.command("Try","work:event",{
        a.rewrite_at(work,"A","C"),a.discard(a.copy_at(work)),a.guard(false,"rollback"),
    }),
    D.command("Cancel","work:event",{a.cancel_at(work)}),
}
for _,name in ipairs({"A","B","C","D"}) do
    table.insert(definitions,D.procedure(name,"",{}))
    table.insert(definitions,D.command("Post"..name,"",{},"event",a.enqueue(a.actor(),name)))
end
for _,tie in ipairs({"oldest","newest"}) do
    local policy={tiers={{"B","C"},{"A"},{"D"}},tie=tie}
    local selected=plan(tie,policy,tie..".next",a.history("Cut"))
    table.insert(definitions,selected.definitions[1])
end
local s=require("lua.strata").open(arg[1],{entities={{id=1}},definitions=definitions})
local function nextPair(first,last)
    C.equal("earliest eligible",s:query(1,"oldest.next",{}),first)
    C.equal("latest eligible",s:query(1,"newest.next",{}),last)
    s=C.recover(s)
end
local function post(name) return assert(s:submit(1,"Post"..name,{})) end
local excluded=post("C")
C.command(s,1,"Boundary",{})
nextPair(0,0)
local low=post("A")
local high=post("B")
post("D")
C.command(s,1,"Try",{low},"rollback")
nextPair(high,high)
C.command(s,1,"Promote",{low})
nextPair(low,high)
local copy=assert(s:submit(1,"Copy",{excluded}))
nextPair(low,copy)
C.command(s,1,"Cancel",{low})
nextPair(high,copy)
C.command(s,1,"Boundary",{})
nextPair(0,0)
