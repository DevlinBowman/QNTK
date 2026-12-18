-- Pay a variable quantity and perform an operation, or hand in two distinct
-- objects. Projection, rejection, late failure and replay exercise the same plan.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local P=require("lua.standard").Payment
local a=require("lua.author")
local payer,source=a.ref(1),a.ref(2)
local amount=a.arg("amount")
local balance=a.get(payer,"credits")
local amountTerm=P.Resource{operation="Spend",subject=payer,amount=amount,balance=balance}
local mark=P.Operation{operation="Mark",subject=source,ready=a.negate(a.get(source,"marked"))}
local items=a.list(a.ref(3),a.ref(4))
local function handIn(op,key)
    return P.Selection{operation=op,subject=payer,candidates=items,selected=a.arg(key)}
end
local params="method:int amount:int left:ref right:ref"
local cost=P.Any("Purchase",{
    params=params,payer=payer,source=source,choice=a.arg("method"),
    authority={{"owner",a.eq(a.actor(),payer),reason="unauthorized"}},
    committed=function(receipt) return {a.emit("Purchased",receipt)} end,
    options={{amountTerm,mark},{handIn("Take","left"),handIn("Give","right")}},
})
local book=D.compose({
    entities={{id=1,credits=8},{id=2},{id=3},{id=4}},
    fields={{"credits","int",0},{"marked","bool",false},{"fail","bool",false}},
    definitions={
        D.fact("Purchased","receipt:event"),
        D.command("Buy",params,{a.invoke("Purchase",a.arg("method"),amount,a.arg("left"),a.arg("right"))}),
        D.command("Block","",{a.set(source,"fail",true)}),
        D.procedure("Spend","payer:ref amount:int",{a.set(payer,"credits",a.sub(balance,amount))}),
        D.procedure("Mark","source:ref",{
            a.guard(a.negate(a.get(source,"fail")),"late failure"),a.set(source,"marked",true),
        }),
        D.procedure("Take","payer:ref item:ref",{a.set(a.arg("item"),"marked",true)}),
        D.procedure("Give","payer:ref item:ref",{a.set(a.arg("item"),"marked",true)}),
    },
},cost,P.library({"Spend","Mark","Take","Give"}))

local s=S.open(arg[1],book)
local function refuse(player,args)
    local before=s:save()
    assert(s:query(player,"Purchase.allowed",args)==0 and not s:submit(player,"Buy",args))
    assert(s:save()==before)
end
refuse(2,{1,4,3,4})
refuse(1,{3,2,3,4})
refuse(1,{1,9,3,4})
refuse(1,{1,-1,3,4})
refuse(1,{2,1,4,4})
refuse(1,{2,1,1,4})
local purchase={1,6,1,1}
local failed=s:fork()
assert(failed:submit(1,"Block",{}))
local before=failed:save()
local ok,why=failed:submit(1,"Buy",purchase)
assert(not ok and why=="late failure" and failed:save()==before)
before=s:save()
assert(s:query(1,"Purchase.allowed",purchase)==1 and s:save()==before)
assert(s:submit(1,"Buy",purchase) and s:get(1,"credits")==2 and s:get(2,"marked")==1)
local fact=s:record("Payment","Spend").fact
local item=s:entry(s:position(s:events(fact)[1])).args
assert(item[1]==s:events("Payment.opened")[1] and item[2]==1 and item[3]==1 and item[4]==6)
assert(#s:events("Payment.committed")==1 and #s:events("Payment.Take.paid")==0)
s=s:restore(s:save())
refuse(1,{1,1,3,4})
assert(s:query(1,"Purchase.allowed",{2,-1,3,4})==1)
assert(s:submit(1,"Buy",{2,-1,3,4}) and s:get(3,"marked")==1 and s:get(4,"marked")==1)
local selected=s:entry(s:position(s:events("Payment.Give.paid")[1])).args
assert(selected[1]==s:events("Payment.opened")[2] and selected[2]==1 and selected[3]==4)
assert(#s:events("Payment.committed")==2 and s:get(1,"credits")==2 and s:save()==s:replay():save())
assert(#s:events("Purchased")==2 and #failed:events("Purchased")==0)
for index,event in ipairs(s:events("Purchased")) do
    local receipt=s:entry(s:position(event)).args[1]
    assert(receipt==s:events("Payment.opened")[index])
    assert(s:position(event)>s:position(P.inspect(s,1,receipt).committed))
end
