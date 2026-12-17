-- A recognizable name does not grant the role of an unrelated symbol.
-- Exercise malformed declarations beside valid derived relationships.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local C=require("tests.contracts.check")
local a=require("lua.author")
local reject=C.rejects
local defs=S.Definitions()
local thing=defs:concept("Thing",{where=function() return true end})
local relation=defs:relation("Same",{from=thing,to=thing,where=a.eq})
C.equal("predicate has no storage",relation.field,nil)
reject("the symbol owns",R.relation,relation,{from=thing})
reject("expected concept endpoints",R.relation,S.Symbols.define("Relation","Bad"),{})
reject("unsupported field option",defs.field,defs,"x","int",0,{extra=true})
reject("expected zone owner",defs.zone,defs,"Bag",{owner="Thing",accepts=thing})
reject("expected an owned zone",defs.viewerList,defs,"Mine",thing)
reject("invalid export",S.Zone.define,"Cards",{export={unknown=true}})
reject("unknown action",S.Zone.define,"Cards",{requires={unknown={}}})
local function attach(reason,zone,owner)
    reject(reason,S.Attachment.define,"Link",{unbound=1,container={zone=zone,owner=owner}})
end
attach("ordered container",thing)
attach("ordered container",S.Symbols.define("Zone","NoOwner"))
attach("container owner field",S.Symbols.define("Zone","Box",{owner=thing}),thing)
local fact=D.fact("Signal","item:ref")
reject("expected an unannotated fact",D.context,D.command("Start","",{}),{})
reject("invalid evidence role",D.context,fact,{item={role=2}})
local proc=D.scope(D.procedure("Use","",{}),"chain")
reject("invalid scope",D.scope,proc,"action")
local function rule(name,before)
    local r=D.rule("after",name,"Signal",{})
    r.beforeRule=before
    return r
end
local game=D.compose({},{rules={rule("First"),rule("Last"),rule("Middle","Last"),rule("Tail","Absent")}})
local order={}
for i,r in ipairs(game.rules) do order[i]=r.name end
C.list("relative order",order,{"First","Middle","Last","Tail"})
local collection=require("lua.standard.collections")
local query=S.Symbols.define("Query","Roster")
C.equal("implicit list",collection.items(query).op,"call")
local targets=S.Targets
reject("unknown target selector",targets.link,{},{selector=thing},{})
reject("invalid capture name",targets.define,{captures={{name=1}}})
reject("invalid input name",targets.define,{payment={inputs={{name=1}}}})
local job=S.Symbols.define("Concept","Task",{identity="event"})
local domain=S.Pending.domain(job)
local cancel=S.Pending.interventions(domain.contract,{cancel="Stop",cancelled="Stopped"})
local give=S.Pending.interventions(domain.contract,{transfer="Give",changed="Moved",participant=thing})
C.equal("cancel only",cancel:build().definitions[2].name,"Stopped")
C.equal("transfer only",give:build().definitions[2].name,"Moved")
local plan=targets.define{targets={targets.bind("job",domain:selector("Jobs",{}))},
    configure=function(input) input.payment=true end}
C.equal("work customization",plan.fixed[1].payment,true)
local measure=require("lua.standard.measurement").measure
local outcomes=require("lua.standard.outcomes")
local call=a.discard(a.invoke("Use"))
C.equal("discarded call",measure(call,"Signal").inputs[1].name,"Use")
reject("expected an action",measure,a.ref(1),"Signal")
local captured=outcomes.capture("result",call)
C.equal("discarded capture",captured.call.name,"Use")
reject("expected an event expression",outcomes.occurrence,"Signal",1)
reject("unknown outcome option",captured.outcomes,captured,"Signal",{unique=true})
C.equal("distinct role",captured:outcomes("Signal",{distinctRole="item"}).items.distinctRole,"item")
