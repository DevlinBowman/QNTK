-- A method choice, a nested debit and a later target offer must leave one
-- declaration linked to the selected payment through both suspensions.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local engine=require("lua.strata")
local a=require("lua.author")
local T,P=S.Timing,S.Payment
local payer,origin=a.ref(1),a.ref(2)
local profiles={Order=T.define{
    activation=T.Requested,execution=T.Queued,interruption=T.Open,
    allowance={a.eq(a.actor(),payer)},
}}
local function price(operation,field,n)
    return P.Resource{operation=operation,amount=n,subject=payer,balance=a.get(payer,field)}
end
local fee=price("Coin","coins",1)
local methods=P.Any("Fare",{
    payer=payer,source=origin,methods={a.ref(3),a.ref(4)},
    options={{price("Coin","coins",3)},{price("Ticket","tickets",1)}},
})
local dispatch=S.Declaration.define("Travel",{
    profiles=profiles,timing="Order",source=origin,payment=methods,
    work={controller=payer,proc="Visit",args={a.empty()},slots={{
        name="destination",items=function() return a.list(a.ref(5),a.ref(6)) end,
    }}},
})
local function debit(op,field)
    return D.procedure(op,"who:ref amount:int",{
        a.set(a.arg("who"),field,a.sub(a.get(a.arg("who"),field),a.arg("amount"))),
    })
end
local charge=P.All{payer=payer,source=origin,terms={fee}}
local s=engine.open(arg[1],S.compose({
    entities={{id=1,coins=4,tickets=1},{id=2},{id=3},{id=4},{id=5},{id=6}},
    fields={{"coins","int",0},{"tickets","int",0}},
    definitions={
        debit("Coin","coins"),debit("Ticket","tickets"),
        D.procedure("Visit","targets:list",{}),
        D.interrupt("Intrude","",{a.transfer(a.actor())}),
    },
    rules={D.rule("after","Fee","Payment.committed",{
        a.when(a.eq(a.event_count("Payment.committed"),1),charge.apply),
    })},
},P.library({"Coin","Ticket"}),T.library(profiles),S.Declaration.library(),methods,dispatch))

local before=s:save()
assert(s:query(1,"Travel.allowed",{})==1 and s:query(2,"Travel.allowed",{})==0 and s:save()==before)
assert(s:submit(1,"Travel.play",{}))
assert(s:pending(1).name=="Fare.method" and not s:pending(2) and not s:submit(2,"Intrude",{}))
assert(#s:events("Payment.opened")==0 and #s:events("Declaration.committed")==0)
for method=3,4 do
    local branch=s:restore(s:save())
    assert(branch:answer(1,branch:pending(1),method))
    local q=assert(branch:pending(1))
    local bills=branch:events("Payment.opened")
    assert(q.name=="destination" and #bills==2)
    local d=S.Declaration.inspect(branch,1,"work",q.work)
    assert(d.status=="targeting" and d.payment==bills[1])
    assert(branch:packet_of(bills[1])==d.request and d.packet==d.request)
    assert(branch:packet_of(bills[2])==0)
    assert(not S.Declaration.inspect(branch,1,"payment",bills[2]))
    local op=P.inspect(branch,1,d.payment).lines[1].operation
    assert(op==(method==3 and "Coin" or "Ticket"))
    assert(branch:get(1,"coins")== (method==3 and 0 or 3))
    assert(branch:get(1,"tickets")== (method==3 and 1 or 0))
    branch=branch:restore(branch:save())
    assert(branch:answer(1,branch:pending(1),6))
    local accepted=S.Declaration.inspect(branch,1,"payment",d.payment)
    assert(accepted.status=="admitted" and accepted.work==q.work and accepted.commitment==d.commitment)
    assert(#branch:events("Payment.opened")==2 and branch:save()==branch:replay():save())
end
