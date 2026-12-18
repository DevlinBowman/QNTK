-- Consent binds only the selected supplier's period. A mandatory
-- method picker instead excludes interrupts until the debit completes.
local a=require("lua.author")
local D=require("lua.standard.definition")
local P=require("lua.standard.payment")
local C=require("tests.contracts.check")
local payer=a.ref(1)
local function charge(id)
    local who=a.ref(id)
    return P.Resource{operation="Spend",subject=who,amount=1,balance=a.get(who,"balance"),
        boundary=function(item) return a.get(item,"epoch") end}
end
local function offer(name,choice,methods)
    return P.Any(name,{payer=payer,source=payer,choice=choice,methods=methods,
        options={{charge(2)},{charge(3)}}})
end
local chosen=offer("Chosen",a.get(payer,"choice"))
local named=offer("Named",nil,{a.ref(2),a.ref(3)})
C.rejects("expected distinct method",offer,"Bad",nil,{a.actor(),a.ref(3)})
C.rejects("direct choice requires",P.Resolution,"Bad",{plan=chosen,direct=true})
C.rejects("expected a complete payment",P.Resolution,"Bad",{plan={}})
local who=a.arg("who")
local game=D.compose({
    entities={{id=1},{id=2},{id=3}},
    fields={{"choice","int",1},{"balance","int",1},{"epoch","event",0}},
    definitions={
        D.procedure("Spend","who:ref n:int",{a.set(who,"balance",a.sub(a.get(who,"balance"),a.arg("n")))}),
        D.command("Confirm","",{a.discard(a.invoke("ConfirmFee"))}),
        D.command("Select","",{a.discard(a.invoke("SelectFee"))}),
        D.interrupt("Renew","who:ref",{a.set(who,"epoch",a.anchor())}),
    },
},P.library({"Spend"}),chosen,named,
    P.Resolution("ConfirmFee",{plan=chosen,optional=true}),
    P.Resolution("SelectFee",{plan=named,direct=true}))
local base=require("lua.strata").open(arg[1],game)
local function pending(command)
    local s=base:fork()
    assert(s:submit(1,command,{}))
    return s:restore(s:save())
end
local function balance(s,id)
    C.equal("first supplier",s:get(2,"balance"),id==2 and 0 or 1)
    C.equal("second supplier",s:get(3,"balance"),id==3 and 0 or 1)
    C.recover(s)
end
for id=2,3 do
    local s=pending("Confirm")
    assert(s:submit(1,"Renew",{id}))
    local before=s:save()
    local ok,why=s:answer(1,s:pending(1),1)
    if id==2 then
        assert(not ok and why=="allowance expired",why)
        C.unchanged("expired period",s,before)
        assert(s:decline(1,s:pending(1)))
        balance(s,nil)
    else
        assert(ok,why)
        balance(s,2)
    end
end
local s=pending("Select")
local q=assert(s:pending(1))
C.list("available methods",q.choices,{2,3})
C.equal("required choice",q.requirement,"must")
local before=s:save()
assert(not s:submit(1,"Renew",{3}))
assert(not s:decline(1,q))
C.unchanged("protected payment",s,before)
assert(s:answer(1,q,3))
balance(s,3)
