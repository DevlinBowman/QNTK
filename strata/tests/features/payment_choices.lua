-- Project viable methods and reserve constrained objects before spending.
-- An answer can narrow future options but cannot strand the final slot.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local P=require("lua.standard").Payment
local a=require("lua.author")
local one,two,three,four=a.ref(1),a.ref(2),a.ref(3),a.ref(4)
local function pick(pool)
    return P.Selection{subject=one,operation="Return",candidates=pool}
end
local first=a.list(two,three,four)
local second=a.list(three,four)
local last=a.list(two)
local balance=a.get(one,"credits")
local credits=P.Resource{subject=one,amount=3,balance=balance,operation="Spend"}
local methods=P.Any("Checkout",{
    payer=one,source=one,methods={a.ref(5),a.ref(6),a.ref(7)},
    authority={{"owner",a.eq(one,a.actor())}},
    options={{credits},{pick(first),pick(second),pick(last)},{pick(last),pick(last)}},
})
local function game(n)
    local item=a.arg("item")
    return S.open(arg[1],D.compose({
        fields={{"credits","int",0},{"returned","bool",false}},
        entities={{id=1,credits=n},{id=2},{id=3},{id=4},{id=5},{id=6},{id=7}},
        definitions={
            D.command("Buy","",{a.invoke("Checkout")}),
            D.interrupt("Seize","",{a.transfer(a.actor())}),
            D.procedure("Spend","supplier:ref n:int",{a.set(one,"credits",a.sub(balance,a.arg("n")))}),
            D.procedure("Return","supplier:ref item:ref",{
                a.guard(a.negate(a.get(item,"returned")),"double return"),a.set(item,"returned",true),
            }),
        },
    },methods,P.library({"Spend","Return"})))
end
local function choose(s)
    local q=assert(s:pending(1))
    assert(table.concat(q.choices,",")=="3,4")
    local before=s:save()
    assert(not s:answer(1,q,2) and not s:submit(2,"Seize",{}) and s:save()==before)
    assert(#s:events("Payment.opened")==0 and #s:events("Return")==0)
    s=s:restore(s:save())
    assert(s:answer(1,s:pending(1),4) and not s:pending(1))
    local bill=P.inspect(s,1,s:events("Payment.opened")[1])
    assert(#bill.lines==3 and bill.lines[1].subject==4 and bill.lines[2].subject==3 and bill.lines[3].subject==2)
    assert(s:save()==s:replay():save())
end
local s=game(3)
local before=s:save()
assert(table.concat(s:query_items(1,"Checkout.options",{}),",")=="5,6")
assert(#s:query_items(2,"Checkout.options",{})==0 and not s:submit(2,"Buy",{}))
assert(s:save()==before and s:submit(1,"Buy",{}))
assert(table.concat(s:pending(1).choices,",")=="5,6" and not s:submit(2,"Seize",{}))
local cash=s:fork()
assert(cash:answer(1,cash:pending(1),5) and cash:get(1,"credits")==0 and #cash:events("Return")==0)
s=s:restore(s:save())
assert(s:answer(1,s:pending(1),6))
choose(s)
local single=game(0)
assert(single:submit(1,"Buy",{}))
choose(single)
