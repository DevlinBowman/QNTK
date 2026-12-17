-- An operation added by category has no numeric account to reserve.
-- Without the addition policy an omitted term must stay absent.
local S=require("lua.standard")
local P=S.Payment
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local C=require("tests.contracts.check")
local a=require("lua.author")
local one=a.ref(1)
local stamp=P.Cost("Stamp",{
    ready=function(who) return a.negate(a.get(who,"used")) end,
    debit=function(who) return {a.set(who,"used",true)} end,reason="already used",
})
local function adjust(_,ctx)
    return function(base) return a.add(base,ctx.category) end
end
local simple=P.pricing("Simple",{costs={stamp},adjust=adjust})
C.equal("omitted without policy",simple:plan({},{category=1}),nil)
local policy=P.pricing("Rate",{costs={stamp},adjust=adjust,active=function() return true end})
local bill=policy:plan({},{category=1})
bill.params=""
local book=S.compose({entities={{id=1}},fields={{"used","bool",false}},
    definitions={D.command("Run","",{a.invoke("Pay")})},
},policy:library(),R.action("Pay",bill))
local s=require("lua.strata").open(arg[1],book)
C.command(s,1,"Run",{})
C.equal("operation debited",s:get(1,"used"),1)
C.command(s,1,"Run",{},"already used")
C.recover(s)
