-- Reuse one modifier across separate payment instruments. Spending and
-- attribution must survive nested purchases, late failure and restoration.
local engine=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local S=require("lua.standard")
local one=a.ref(1)
local price=S.Modifiers.define("Discount",{
    params="price:int",target=one,base=a.arg("price"),
    layers={{
        kind=7,operation="set",
        value=function(item,current) return a.max(0,a.sub(current,a.get(item,"strength"))) end,
        claim=function(_,initial) return a.lt(0,initial) end,
    }},
})

local function term(name,key)
    return S.Payment.Resource{
        key=key,operation=name,amount=a.arg("price"),minimum=0,subject=one,
        balance=a.get(one,key),adjust=price.quote,
    }
end
local plan=S.Payment.All{payer=one,source=one,terms={term("Spend","funds"),term("Burn","fuel")}}
plan.params="price:int"
local function spend(name,key)
    return D.procedure(name,"subject:ref amount:int",{
        a.set(one,key,a.sub(a.get(one,key),a.arg("amount"))),
    })
end
local book=S.compose({
    entities={{id=1,funds=8,fuel=7}},fields={{"funds","int",0},{"fuel","int",0}},
    definitions={
        spend("Spend","funds"),spend("Burn","fuel"),
        D.command("Coupon","uses:int",{},"ref",a.invoke("Bind",7,one,one,a.arg("uses"),0,3)),
        D.command("Pay","price:int",{a.invoke("Purchase",a.arg("price"))}),
        D.command("Abort","",{a.invoke("Purchase",2),a.guard(false,"rejected after debit")}),
    },
    rules={D.rule("after","Nested","Payment.opened",{
        a.when(a.eq(a.event_count("Payment.opened"),1),{a.invoke("Purchase",2)}),
    })},
},S.Bindings.library(1),price,S.Payment.library({"Spend","Burn"}),R.action("Purchase",plan))

local s=engine.open(arg[1],book)
local first=assert(s:submit(1,"Coupon",{1}))
local second=assert(s:submit(1,"Coupon",{2}))
local before=s:save()
assert(s:query(1,"Purchase.allowed",{2})==1 and s:query(1,"Purchase.allowed",{16})==0)
assert(not s:submit(1,"Abort",{}) and s:save()==before)
assert(s:submit(1,"Pay",{2}))
local events=s:events("Payment.opened")
assert(#events==2)
local outer=S.Payment.inspect(s,1,events[1])
local inner=S.Payment.inspect(s,1,events[2])
assert(#outer.adjustments==2 and #inner.adjustments==2)
for _,row in ipairs(outer.adjustments) do
    assert(#row.changes==1 and row.changes[1].binding==first)
    assert(row.changes[1].before==2 and row.changes[1].after==0)
    assert(row.amount==0 and #row.contributors==1 and row.contributors[1]==first)
    assert(#row.uses==2 and row.uses[1]==first and row.uses[2]==second)
end
for _,row in ipairs(inner.adjustments) do
    assert(#row.changes==1 and row.changes[1].binding==second)
    assert(row.changes[1].before==2 and row.changes[1].after==0)
    assert(#row.uses==1 and row.uses[1]==second and row.contributors[1]==second)
end
assert(s:query(1,"Discount",{3})==3 and s:get(1,"funds")==8 and s:get(1,"fuel")==7)
assert(s:save()==s:restore(s:save()):replay():save())
