-- Exercise custom selectors through the target plan. Independent checks
-- compare the ordered pools, membership and revalidation after a handoff.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local T=S.Targets
local define=S.Symbols.define
local person=define("Concept","Person")
local first=define("Selector","First",{result=person})
local other=define("Selector","Other",{result=person,anchor=person})
local job=define("Concept","Job",{identity="event"})
local tasks=define("Selector","Tasks",{work=true,result=job})
local controller=a.actor()
local one,two=a.ref(1),a.ref(2)
local function candidates(selector,ctx)
    local candidate=a.var("candidate")
    local items=a.list(two,one)
    if selector==first then return items end
    return a.filter(items,"candidate",a.negate(a.eq(candidate,ctx.origin)))
end
local function viewpoint(origin,source) return {origin=origin,source=source} end
local pair=T.define{
    items=candidates,viewpoint=viewpoint,origin="who",context="who:ref",
    targets={T.bind("lead",first),T.bind("peer",other,{anchor="lead"})},
}
-- Each participant is picked from the same independent pool. Excluding a
-- prior pick preserves the original viewpoint, unlike an anchored selector.
local lead=T.bind("lead",first)
local distinct=T.define{items=candidates,targets={lead,T.bind("peer",first,{exclude=lead})}}
local unique=distinct:recheck(a.arg,controller)
assert(not pcall(T.define,{items=candidates,targets={T.bind("peer",first,{exclude=lead})}}))
local valid,complete=pair:recheck(a.arg,controller)
local function accepts(selector,ctx,item)
    if selector==tasks then
        return a.and_then(a.matching_at(item,"Task"),a.eq(a.owner_at(item),ctx.dependency))
    end
    return a.contains(candidates(selector,ctx),item)
end
local function narrow(items)
    local owner=a.var("owner")
    return a.filter(items,"owner",a.any(a.work_items(),"job",accepts(tasks,{dependency=owner},a.var("job"))))
end
local function taskPlan(reduce)
    local lead=T.bind("lead",first)
    return T.define{items=candidates,accepts=accepts,narrow=reduce,
        targets={lead,T.bind("task",tasks,{source=lead})}}
end
local function sources(plan)
    return plan:pool(plan.entities[1],{controller=controller},nil,nil,true)
end
local plan=taskPlan(narrow)
local validTask,completeTask=plan:recheck(a.arg,controller)
C.equal("custom work has no pending receipt",#plan:selections(a.arg("work"),"Review"),0)

local P=S.Payment
local term=P.Selection{operation="Give",bind="supply",subject=controller,candidates=a.list(two)}
local bill=P.All{payer=controller,source=controller,terms={term}}
local purchase=T.define{payment=bill}
C.equal("no targets to reset",#purchase:reset(a.arg("work"),"Buy"),0)
local product=purchase:read(a.arg("supply"))
local defs={
    D.query("Distinct","targets:list","bool",unique),
    D.query("Remaining","lead:ref","list",distinct:pool(distinct.entities[2],{})),
    D.query("Different","x:ref y:ref","bool",a.invoke("Distinct",a.list(a.arg("x"),a.arg("y")))),
    D.query("Pair","who:ref targets:list","bool",a.and_then(complete,valid)),
    D.query("Peers","lead:ref","list",pair:pool(pair.entities[2],{origin=one})),
    D.query("Match","targets:list task:event","bool",a.and_then(completeTask,validTask)),
    D.query("Sources","","list",sources(plan)),
    D.query("Unrestricted","","list",sources(taskPlan())),
    D.query("Check","x:ref y:ref","bool",a.invoke("Pair",one,a.list(a.arg("x"),a.arg("y")))),
    D.query("Eligible","x:ref task:event","bool",a.invoke("Match",a.list(a.arg("x")),a.arg("task"))),
    D.procedure("Task","",{}),
    D.command("Open","",{},"event",a.enqueue(controller,"Task")),
    D.command("Take","work:event",{a.handoff_at(a.arg("work"),controller)}),
    D.command("Cancel","",{a.cancel()}),
    D.command("Use","supply:optional_ref",{},"ref",product),
    D.command("Skip","supply:optional_ref",{a.when(term.present,{a.discard(product)})}),
}
local game=S.compose({entities={{id=1},{id=2}},definitions=defs},P.library({"Give"}))
local s=require("lua.strata").open(arg[1],game)
for x=1,2 do
    C.list("prior pick excluded",s:query_items(1,"Remaining",{x}),{3-x})
    C.list("anchored viewpoint",s:query_items(1,"Peers",{x}),{3-x})
    for y=1,2 do
        C.equal("distinct on recheck",s:query(1,"Different",{x,y}),x~=y and 1 or 0)
        C.equal("pair membership",s:query(1,"Check",{x,y}),x~=y and 1 or 0)
    end
end
C.list("without reducer",s:query_items(1,"Unrestricted",{}),{2,1})
C.list("no matching work",s:query_items(1,"Sources",{}),{})
local task=assert(s:submit(2,"Open",{}))
C.list("owner filter",s:query_items(1,"Sources",{}),{2})
C.equal("eligible pair",s:query(1,"Eligible",{2,task}),1)
C.equal("wrong source",s:query(1,"Eligible",{1,task}),0)
C.command(s,1,"Take",{task})
s=C.recover(s)
C.list("new owner",s:query_items(1,"Sources",{}),{1})
C.equal("old owner",s:query(1,"Eligible",{2,task}),0)
C.equal("new owner",s:query(1,"Eligible",{1,task}),1)
C.command(s,1,"Cancel",{})
C.equal("stale task",s:query(1,"Eligible",{2,task}),0)
C.list("cancelled owner",s:query_items(1,"Sources",{}),{})
C.equal("payment product",s:submit(1,"Use",{2}),2)
C.command(s,1,"Skip",{0})
C.command(s,1,"Use",{0},"payment supplied no subject")
C.recover(s)
