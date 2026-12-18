-- Independently change who pays, what they pay for and which payment
-- they authorized. Each option stays affordable throughout the interruption.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local P=S.Payment
local desk=a.ref(1)
local payer,source=a.get(desk,"account"),a.get(desk,"order")
local function price(amount)
    return {P.Resource{operation="Spend",subject=payer,amount=amount,balance=a.get(payer,"funds")}}
end

local function open()
    local plan=P.Any("Rates",{payer=payer,source=source,choice=a.get(desk,"rate"),options={price(1),price(2)}})
    local invoice=P.Resolution("Invoice",{plan=plan,optional=true})
    local who=a.arg("who")
    local book=S.compose({
        fields={{"account","ref",2},{"order","ref",4},{"rate","int",1},{"funds","int",4}},
        entities={{id=1},{id=2},{id=3},{id=4},{id=5}},
        definitions={
            D.procedure("Spend","who:ref n:int",{a.set(who,"funds",a.sub(a.get(who,"funds"),a.arg("n")))}),
            D.ability("Sale","",{a.discard(invoice.invoke())}),
            D.command("Request","",{},"event",a.enqueue(desk,"Sale")),
            D.command("Start","",{a.resolve()}),
            D.interrupt("Reassign","",{a.set(desk,"account",a.ref(3))}),
            D.interrupt("Replace","",{a.set(desk,"order",a.ref(5))}),
            D.interrupt("Reprice","",{a.set(desk,"rate",2)}),
            D.query("Affordable","","bool",invoice.allowed()),
        },
    },P.library({"Spend"}),plan,invoice)
    local s=require("lua.strata").open(arg[1],book)
    local work=assert(s:submit(1,"Request",{}))
    assert(s:submit(1,"Start",{}))
    return s,work
end

local function settle(s,work,change,reason)
    assert(s:submit(1,change,{}))
    s=C.recover(s)
    C.equal("still affordable",s:query(1,"Affordable",{}),1)
    local offer=assert(s:pending(2))
    C.equal("chooser privacy",s:pending(3),nil)
    local saved=s:save()
    local ok,why=s:answer(2,offer,1)
    C.equal(change.." consent",ok~=nil,false)
    C.equal("changed term",why,reason)
    C.unchanged("rejected answer",s,saved)
    C.equal("no decision",P.inspectResolution(s,1,work),nil)
    assert(s:decline(2,s:pending(2)))
    local decision=P.inspectResolution(s,1,work)
    C.equal("declined",decision.status,"declined")
    C.equal("original payer",decision.payer,2)
    C.equal("original source",decision.source,4)
    C.equal("no debit",#s:events("Payment.opened"),0)
    for id=2,3 do C.equal("retained funds",s:get(id,"funds"),4) end
    C.recover(s)
end

local s,work=open()
local before=s:save()
settle(s:fork(),work,"Replace","payment source changed")
settle(s:fork(),work,"Reassign","payer changed")
settle(s:fork(),work,"Reprice","payment option changed")
C.unchanged("pending fork",s,before)
assert(s:answer(2,s:pending(2),1))
local receipt=P.inspect(s,1,P.inspectResolution(s,1,work).receipt)
C.equal("charged payer",receipt.payer,2)
C.equal("charged source",receipt.source,4)
C.equal("amount",receipt.lines[1].amount,1)
C.equal("funds",s:get(2,"funds"),3)
C.recover(s)
