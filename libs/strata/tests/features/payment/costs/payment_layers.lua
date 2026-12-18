-- A single license adds a handling fee, then waives it at the cap.
-- A selection can suspend between pricing and committing this exact quote.
local S=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local std=require("lua.standard")
local P=std.Payment
local R=require("lua.standard.rulebook")
local owner,permit=a.ref(1),a.ref(2)
local function licenses() return a.list(permit) end
local price=std.Modifiers.define("Fee",{
    target=owner,base=a.arg("base"),params="base:int",
    layers={
        {bindings=licenses,operation="add",value=function(id) return a.get(id,"fee") end},
        {bindings=licenses,operation="min",value=function(id) return a.get(id,"cap") end},
    },
})
local plan=P.All{payer=owner,source=permit,terms={
    P.Resource{subject=owner,operation="Charge",balance=a.get(owner,"balance"),amount=4,adjust=price.quote},
    P.Selection{subject=owner,operation="Trade",candidates=a.list(a.ref(3),a.ref(4))},
}}
local spec=D.compose({
    fields={{"balance","int",0},{"fee","int",0},{"cap","int",0}},
    entities={{id=1,balance=4},{id=2,fee=3,cap=4},{id=3},{id=4}},
    definitions={
        D.procedure("Charge","buyer:ref n:int",{a.set(owner,"balance",a.sub(a.get(owner,"balance"),a.arg("n")))}),
        D.procedure("Trade","buyer:ref item:ref",{a.retire(a.arg("item"))}),
        D.command("Order","",{a.invoke("Purchase")}),
    },
    rules={D.rule("after","NewRates","Payment.opened",{
        a.set(permit,"fee",10),a.set(permit,"cap",9),
        a.discard(a.invoke("Fee.contributors",8)),
    })},
},price,P.library({"Charge","Trade"}),R.action("Purchase",plan))

local function paid(s,choice)
    local question=assert(s:pending(1))
    assert(s:answer(1,question,choice))
    local receipt=assert(s:events("Payment.opened")[1])
    local bill=P.inspect(s,1,receipt)
    assert(#bill.adjustments==1 and bill.lines[2].subject==choice and s:get(1,"balance")==0)
    local row=bill.adjustments[1]
    assert(row.amount==row.base and row.amount==4 and #row.contributors==1)
    local fee,cap=unpack(row.changes)
    assert(#row.changes==2 and fee.binding==2 and cap.binding==2)
    assert(fee.layer==1 and fee.before==4 and fee.after==7)
    assert(cap.layer==2 and cap.before==7 and cap.after==4)
    assert(s:query(1,"Payment.changeAt",{row.event,1})==cap.event)
    assert(s:query(1,"Payment.changeAt",{row.event,2})==fee.event)
    assert(s:query(1,"Payment.changeAt",{row.event,3})==0)
    assert(s:save()==s:replay():save())
end

local s=S.open(arg[1],spec)
assert(s:submit(1,"Order",{}) and not s:pending(2))
local saved=s:save()
assert(#s:events("Payment.change")==0 and s:get(1,"balance")==4)
assert(not s:answer(1,s:pending(1),2) and s:save()==saved)
paid(s:restore(saved),3)
paid(s:fork(),4)
assert(s:save()==saved)

require("tests.support.pricing")(arg[1])
