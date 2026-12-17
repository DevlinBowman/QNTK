-- A port charges the pilot while the dispatcher resolves a voyage. A change
-- of command during the quote must never redirect or silently authorize a fee.
local a=require("lua.author")
local D=require("lua.standard.definition")
local P=require("lua.standard.payment")
local S=require("lua.strata")
local pilot,vessel=a.arg("pilot"),a.arg("vessel")
local params="pilot:ref vessel:ref"
local plan=P.All{payer=pilot,source=vessel,
    authority={{"pilot",a.eq(a.get(vessel,"pilot"),pilot),reason="pilot replaced"}},
    terms={P.Resource{operation="Spend",amount=2,subject=pilot,balance=a.get(pilot,"credits")}}}
local function toll(name,optional)
    return P.Resolution(name,{params=params,optional=optional,plan=plan})
end
local methods=P.Any("Fees",{payer=pilot,source=vessel,params=params,methods={a.ref(4),a.ref(5)},
    options={
        {P.Resource{operation="Spend",amount=1,subject=pilot,balance=a.get(pilot,"credits")}},
        {authority={{"pilot",a.eq(a.get(vessel,"pilot"),pilot),reason="pilot replaced"}},
            terms={P.Resource{operation="Spend",amount=3,subject=pilot,balance=a.get(pilot,"credits")}}},
    }})
local game=D.compose({
    entities={{id=1},{id=2,credits=3},{id=3,pilot=2},{id=4},{id=5}},
    fields={{"credits","int",0},{"pilot","ref",1}},
    definitions={
        D.procedure("Spend","pilot:ref n:int",{a.set(pilot,"credits",a.sub(a.get(pilot,"credits"),a.arg("n")))}),
        D.command("Launch","",{},"event",a.enqueue(a.actor(),"Sail",a.ref(2),a.ref(3))),
        D.ability("Sail",params,{a.discard(a.invoke("Passage",pilot,vessel))}),
        D.command("Ferry","",{},"event",a.enqueue(a.actor(),"Cross",a.ref(2),a.ref(3))),
        D.ability("Cross",params,{a.discard(a.invoke("Fare",pilot,vessel))}),
        D.command("Start","",{},"event",a.enqueue(a.actor(),"Voyage",a.ref(2),a.ref(3))),
        D.command("Run","",{a.resolve()}),
        D.interrupt("Replace","",{a.set(a.ref(3),"pilot",a.ref(1))}),
        D.interrupt("Fine","",{a.invoke("Spend",a.ref(2),2)}),
        D.ability("Voyage",params,{
            a.discard(a.invoke("Lock",pilot,vessel)),a.discard(a.invoke("Dock",pilot,vessel)),
        }),
    },
},P.library({"Spend"}),toll("Lock",true),toll("Dock",false),methods,
    P.Resolution("Passage",{plan=methods,optional=true,direct=true}),
    P.Resolution("Fare",{plan=methods,params=params,optional=true}))
local s=S.open(arg[1],game)
local boat=s:fork()
local trip=assert(boat:submit(1,"Launch",{}))
assert(boat:submit(1,"Run",{}))
local quote=assert(boat:pending(2))
assert(quote.requirement=="may" and quote.choices and table.concat(quote.choices,",")=="4,5")
local swapped=boat:fork()
assert(swapped:submit(1,"Replace",{}))
assert(table.concat(swapped:query_items(2,"Fees.options",{2,3}),",")=="4")
local ok,why=swapped:answer(2,swapped:pending(2),5)
assert(not ok and why=="pilot replaced" and swapped:get(2,"credits")==3)
assert(swapped:answer(2,swapped:pending(2),4) and swapped:get(2,"credits")==2)
assert(boat:submit(1,"Fine",{}))
boat=boat:restore(boat:save())
assert(table.concat(boat:query_items(2,"Fees.options",{2,3}),",")=="4")
local current=assert(boat:pending(2))
local snapshot=boat:save()
assert(not boat:answer(2,quote,4) and not boat:answer(2,current,5) and boat:save()==snapshot)
local stay=boat:fork()
assert(stay:decline(2,current) and P.inspectResolution(stay,1,trip).status=="declined")
assert(stay:get(2,"credits")==1 and #stay:events("Payment.opened")==0)
assert(boat:answer(2,current,4) and boat:get(2,"credits")==0)
local ticket=assert(P.inspectResolution(boat,1,trip))
assert(P.inspect(boat,1,ticket.receipt).method==4 and boat:save()==boat:replay():save())
local ferry=s:fork()
local crossing=assert(ferry:submit(1,"Ferry",{}))
assert(ferry:submit(1,"Run",{}) and ferry:answer(2,ferry:pending(2),1))
assert(not P.inspectResolution(ferry,1,crossing) and ferry:get(2,"credits")==3)
ferry=ferry:restore(ferry:save())
assert(ferry:answer(2,ferry:pending(2),5))
local fare=assert(P.inspectResolution(ferry,1,crossing))
assert(fare.status=="paid" and P.inspect(ferry,1,fare.receipt).lines[1].amount==3)
assert(ferry:get(2,"credits")==0 and ferry:save()==ferry:replay():save())
local work=assert(s:submit(1,"Start",{}))
assert(s:query(1,"Lock.allowed",{2,3})==1)
assert(s:submit(1,"Run",{}))
s=s:restore(s:save())
assert(not s:pending(1) and not P.inspectResolution(s,1,work))
local function decision(state,n,name,status)
    local info=assert(P.inspectResolution(state,1,work,n))
    assert(info.payer==2 and info.source==3 and info.name==name and info.status==status)
    if status=="paid" then
        local bill=P.inspect(state,1,info.receipt)
        assert(bill.source==3 and bill.payer==2 and bill.lines[1].amount==2)
    else
        assert(not info.receipt)
    end
    assert(state:save()==state:replay():save())
end
for _,change in ipairs({"Replace","Fine"}) do
    local branch=s:fork()
    assert(branch:submit(1,change,{}))
    local offer=assert(branch:pending(2))
    local saved=branch:save()
    assert(branch:query(1,"Lock.allowed",{2,3})==0 and not branch:answer(2,offer,1))
    assert(branch:save()==saved and branch:decline(2,offer))
    decision(branch,2,"Lock","declined")
    decision(branch,1,"Dock","unavailable")
    assert(#branch:events("Payment.committed")==0)
end
local pass=s:fork()
assert(pass:decline(2,pass:pending(2)) and pass:get(2,"credits")==1)
decision(pass,2,"Lock","declined")
decision(pass,1,"Dock","paid")
assert(s:answer(2,s:pending(2),1) and s:get(2,"credits")==1)
decision(s,2,"Lock","paid")
decision(s,1,"Dock","unavailable")

require("tests.support.named_costs")(arg[1])
