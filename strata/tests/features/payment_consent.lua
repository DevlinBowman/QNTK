-- An optional payment with an explicit, live method must not switch to a
-- different affordable alternative while the payer is answering.
local a=require("lua.author")
local D=require("lua.standard.definition")
local P=require("lua.standard.payment")
local engine=require("lua.strata")
local payer=a.arg("payer")
local balance=a.get(payer,"credits")
local function price(n)
    return {P.Resource{operation="Spend",subject=payer,balance=balance,amount=n}}
end
local params="payer:ref"
local fees=P.Any("Fees",{params=params,payer=payer,source=payer,choice=a.get(payer,"method"),
    options={price(1),price(3)}})
local name=require("lua.symbol").define("Payment","Fare")
local fare=P.Resolution(name,{optional=true,plan=fees})
assert(not pcall(P.Resolution,name,{params="other:ref",plan=fees}))
assert(not pcall(P.Resolution,name,{params="payer:int",plan=fees}))
local extended=P.Resolution("Extended",{params="route:int payer:ref",plan=fees})
local book=D.compose({
    fields={{"credits","int",3},{"method","int",1}},entities={{id=1}},
    definitions={
        D.procedure("Spend","payer:ref amount:int",{a.set(payer,"credits",a.sub(balance,a.arg("amount")))}),
        D.ability("Travel",params,{a.discard(fare.invoke(payer))}),
        D.command("Start","",{},"event",a.enqueue(a.actor(),"Travel",a.actor())),
        D.command("Go","",{a.resolve()}),
        D.interrupt("Switch","",{a.set(a.ref(1),"method",2)}),
    },
},P.library({"Spend"}),fees,fare,extended)
local s=engine.open(arg[1],book)
assert(s:query(1,"Extended.allowed",{5,1})==1)
local trip=assert(s:submit(1,"Start",{}))
assert(s:submit(1,"Go",{}))
local paid=s:fork()
assert(paid:answer(1,paid:pending(1),1) and paid:get(1,"credits")==2)
assert(paid:save()==paid:replay():save())
assert(s:submit(1,"Switch",{}))
local saved=s:save()
s=s:restore(saved)
assert(s:query(1,"Fare.allowed",{1})==1)
local ok,why=s:answer(1,s:pending(1),1)
assert(not ok and why=="payment option changed","consent switched methods")
assert(s:save()==saved and s:decline(1,s:pending(1)))
assert(P.inspectResolution(s,1,trip).status=="declined" and s:get(1,"credits")==3)
assert(s:save()==s:replay():save())
