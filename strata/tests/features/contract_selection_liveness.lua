-- Separate proposal intent, current eligibility and frozen order. A stale
-- answer can fall back, fail with a specific reason, or invalidate an order.
local a=require("lua.author")
local S=require("lua.standard")
local Q=S.Selection
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one=a.ref(1)
local items=a.lookup("candidate",true)
local list=Q.selector("Eligible",{params="omit:ref",items=items,concept="Allowed"})
local required=Q.requireOne("item",{items=items,chooser=one,prompt="fresh",retiredReason="departed"})
local order=Q.define("Explicit",{mode="order",items=items,chooser=one,forced=false})
local function pick(index)
    return Q.choose("proposed",{chooser=one,items=items,intent=a.list(a.ref(3)),index=index,
        recheck=a.invoke("Eligible",a.ref(1)),
        apply=function(unit) return {a.emit("Taken",unit)} end,
        unavailable={a.emit("Miss")}})
end
local game=S.compose({
    fields={{"candidate","bool",false},{"valid","bool",true},{"ordered","list",0,membership={}}},
    entities={{id=1},{id=2,candidate=true},{id=3,candidate=true}},
    definitions={
        D.fact("Taken","item:ref"),D.fact("Miss",""),
        D.query("Allowed","item:ref","bool",a.get(a.arg("item"),"valid")),list,
        D.command("Propose","",pick(1)),D.command("Ask","",pick(2)),
        D.command("Required","",required,"ref",a.var("item")),
        D.command("Order","",{a.set(one,"ordered",order.select())}),
        D.command("Block","",{a.set(a.ref(3),"valid",false)}),
        D.interrupt("Drop","",{a.retire(a.ref(3))}),
    },
},order)
local s=require("lua.strata").open(arg[1],game)
local proposal=s:fork()
C.command(proposal,1,"Propose",{})
C.equal("eligible intent",C.only(proposal,"Taken").item,3)
C.command(proposal,1,"Block",{})
C.command(proposal,1,"Propose",{})
C.equal("rechecked intent",#proposal:events("Taken"),1)
C.only(C.recover(proposal),"Miss")

local function ask(name)
    local branch=s:fork()
    assert(branch:submit(1,name,{}))
    C.list("live pool",branch:pending(1).choices,{2,3})
    return C.recover(branch)
end
local fallback=ask("Ask")
assert(fallback:answer(1,fallback:pending(1),2))
C.equal("missing intent",C.only(fallback,"Taken").item,2)
local retired=ask("Required")
C.equal("explicit prompt",retired:pending(1).name,"fresh")
C.command(retired,1,"Drop",{})
retired=C.recover(retired)
local before=retired:save()
local value,why=retired:answer(1,retired:pending(1),3)
C.equal("retired reply",value,nil)
C.equal("retirement reason",why,"departed")
C.unchanged("retry after retirement",retired,before)
C.equal("other choice",retired:answer(1,retired:pending(1),2),2)
C.recover(retired)
local ordered=ask("Order")
assert(ordered:answer(1,ordered:pending(1),3))
ordered=C.recover(ordered)
C.equal("prefix private",#ordered:events(order.selected),0)
C.list("explicit last step",ordered:pending(1).choices,{2})
assert(ordered:answer(1,ordered:pending(1),2))
C.list("complete order",ordered:items(ordered:get(1,"ordered")),{3,2})
C.recover(ordered)
