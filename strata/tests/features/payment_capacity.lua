-- Verify projection and spending use the same per-account capacity across
-- aliases, amount modifiers and multiple allocations from one instrument.
local a=require("lua.author")
local S=require("lua.strata")
local D=require("lua.standard.definition")
local P=require("lua.standard").Payment
local payer,other=a.ref(1),a.arg("other")
local function cost(method,who,n,adjust)
    return P.Resource{operation=method,subject=who,amount=n,balance=a.get(who,"credits"),adjust=adjust}
end
local function shared(method,n)
    return P.Resource{operation=method,subject=payer,amount=n,account=payer,pool="common",
        balance=a.invoke("Credits",payer)}
end
local function spend(name)
    local who,n=a.arg("who"),a.arg("n")
    return D.procedure(name,"who:ref n:int",{a.set(who,"credits",a.sub(a.get(who,"credits"),n))})
end
local params="other:ref n:int"
local methods=P.Any("Purchase",{
    params=params,payer=payer,source=payer,methods={a.ref(3),a.ref(4),a.ref(5)},
    options={
        {cost("Buy",payer,6),cost("Fee",other,a.arg("n"))},
        {cost("Buy",payer,3),cost("Buy",payer,4,function(n) return a.sub(n,1) end),cost("Buy",payer,2)},
        {shared("Buy",5),shared("Fee",4)},
    },
})
local book=D.compose({
    fields={{"credits","int",0}},
    entities={{id=1,credits=8},{id=2,credits=4},{id=3},{id=4},{id=5}},
    definitions={
        spend("Buy"),spend("Fee"),
        D.query("Credits","who:ref","int",a.get(a.arg("who"),"credits")),
        D.query("Overflow","","bool",a.within_limits({
            {account=payer,amount=2147483647,limit=2147483647},{account=payer,amount=1,limit=2147483647},
        })),
        D.command("Pay",params,{a.invoke("Purchase",other,a.arg("n"))}),
    },
},P.library({"Buy","Fee"}),methods)
local s=S.open(arg[1],book)
local before=s:save()
assert(s:query(1,"Overflow",{})==0)
assert(table.concat(s:query_items(1,"Purchase.options",{1,3}),",")=="4")
assert(table.concat(s:query_items(1,"Purchase.options",{2,3}),",")=="3,4")
assert(table.concat(s:query_items(1,"Purchase.options",{1,2}),",")=="3,4")
assert(s:save()==before)
local fork=s:fork()
assert(fork:submit(1,"Pay",{2,3}) and fork:answer(1,fork:pending(1),3))
assert(fork:get(1,"credits")==2 and fork:get(2,"credits")==1)
assert(s:submit(1,"Pay",{1,3}) and not s:pending(1) and s:get(1,"credits")==0)
local bill=P.inspect(s,1,s:events("Payment.opened")[1])
assert(#bill.lines==3 and bill.lines[2].amount==3 and bill.adjustments[1].base==4)
assert(s:save()==s:replay():save())
