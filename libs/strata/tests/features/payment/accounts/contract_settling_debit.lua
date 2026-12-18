-- A debit can pause after its reservation is retired. Inspection must
-- distinguish that interval from an active bill or a completed payment.
local S=require("lua.standard")
local a=require("lua.author")
local C=require("tests.contracts.check")
local D=require("lua.standard.definition")
local P=S.Payment
local bill=P.Obligation("Bill",{
    default=1,accept=function() return true end,
    debit=function(who,amount)
        return {a.guard(a.eq(a.prompt("confirm",who,0,1),1),"declined"),a.emit("Charged",amount)}
    end,
    compensate=function() return {} end,
})
local game=S.compose({entities={{id=1}},definitions={
    D.fact("Charged","n:int"),
    D.command("Start","",{},"event",a.invoke("Bill.open",a.actor(),5,0)),
    D.command("Finish","key:event",{a.discard(a.invoke("Bill.settle",a.arg("key")))}),
}},bill)
local s=require("lua.strata").open(arg[1],game)
local key=assert(s:submit(1,"Start",{}))
local function check(phase,n)
    local before=s:save()
    local view=P.inspectObligation(s,1,"Bill",key)
    C.equal("payment stage",view.status,phase)
    C.equal("remaining balance",view.balance,n)
    C.unchanged("inspection",s,before)
end
check("active",5)
assert(s:submit(1,"Finish",{key}))
s=C.recover(s)
check("settling",5)
C.equal("not charged",#s:events("Charged"),0)
local saved=s:save()
assert(not s:answer(1,s:pending(1),0))
C.unchanged("declined settlement",s,saved)
check("settling",5)
assert(s:answer(1,s:pending(1),1))
check("settled",0)
C.equal("one charge",C.only(s,"Charged").n,5)
C.recover(s)
