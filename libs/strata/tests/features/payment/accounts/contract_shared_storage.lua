-- Two spenders use one stored quantity through different pricing policies.
-- The exact sponsor, floor and declared aliases must agree before any debit.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local P=S.Payment
local R=require("lua.standard.rulebook")
local a=require("lua.author")
local C=require("tests.contracts.check")
local definitions=S.Definitions()
local credits=definitions:field("credits","int",5)
local protected=S.Resource.define("Reserve",{field=credits,minimum=1})
local ordinary=S.Resource.define("Cash",{field=credits})
local fare=P.Cost("Fare",{resource=protected})
local tax=P.Cost("Tax",{balance=credits})
local one,two=a.ref(1),a.ref(2)
local first=fare:build(fare(3),{origin=one})
local function invoice(name,second)
    local plan=P.All{payer=one,source=one,terms={first,second}}
    return S.compose(R.action(name,plan),{definitions={
        D.command(name.."Now","",{a.invoke(name)}),
    }})
end
local function charge(who)
    return P.Resource{resource=ordinary,subject=who,amount=2}
end
local function capped(pool)
    return P.Resource{subject=one,operation=ordinary.operation,amount=2,
        balance=a.min(ordinary.available(one),4),pool=pool}
end
local game=S.compose({entities={{id=1},{id=2}}},definitions:library(),protected,ordinary,
    P.library{fare,tax,ordinary.operation},
    invoice("Named",tax:build(tax(2),{origin=one})),
    invoice("Capped",capped(credits)),invoice("Quoted",capped(protected.available)),
    invoice("Alias",charge(one)),invoice("Separate",charge(two)))
local s=require("lua.strata").open(arg[1],game)
for _,name in ipairs({"Named","Alias","Capped","Quoted"}) do
    C.equal(name.." shared reserve",s:query(1,name..".allowed",{}),0)
    C.command(s,1,name.."Now",{},"insufficient combined balance")
end
C.equal("independent balances",s:query(1,"Separate.allowed",{}),1)
C.command(s,1,"SeparateNow",{})
C.equal("first account",s:get(1,"credits"),2)
C.equal("second account",s:get(2,"credits"),3)
local receipt=P.inspect(s,1,s:events("Payment.opened")[1])
C.equal("first operation",receipt.lines[1].operation,protected.operation.name)
C.equal("second operation",receipt.lines[2].operation,ordinary.operation.name)
C.recover(s)
