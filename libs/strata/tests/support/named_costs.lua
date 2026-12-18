-- A ferry accepts coins or a selected ticket. A rejected surrender must
-- leave the ticket, the continuation and the receipt history unchanged.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Session=require("lua.strata")
local P=S.Payment
local fields=S.Definitions()
local balance=fields:field("coins","int",0)
local eligible=fields:field("ticket","bool",false)
local Coins=P.Cost("Coins",{balance=balance})
local Surrender=P.Cost("Surrender",{
    candidates=function() return a.lookup(eligible,true) end,
    debit=function(_,item) return {a.invoke("ReturnTicket",item)} end,
    fulfilled=function(_,item) return a.negate(a.get(item,eligible)) end,
})
local offers=P.offers{coins=Coins,surrender=Surrender}

local function ferry(lib)
    local methods=offers.Methods{
        {id="cash",costs={Coins(2)}},
        {id="pass",costs={Surrender()}},
    }
    local effects={
        a.let("decision",offers.Payment("fare",a.controller(),a.controller(),methods,true)),
        a.when(offers.Paid(a.var("decision")),{a.invoke("Board",a.controller())}),
    }
    local entities={{id=1,coins=2},{id=2,ticket=true},{id=3,ticket=true}}
    local plans=offers.library(effects,entities)
    local item=a.arg("item")
    return Session.open(lib,S.compose({
        entities=entities,fields={{"crossed","bool",false}},
        definitions={
            D.procedure("ReturnTicket","item:ref",{
                a.when(a.eq(item,a.ref(2)),{a.set(item,eligible,false)}),
            }),
            D.export(D.procedure("Board","passenger:ref",{a.set(a.arg("passenger"),"crossed",true)})),
            D.ability("Cross","",effects),
            D.command("Start","",{},"event",a.enqueue(a.actor(),"Cross")),
            D.command("Run","",{a.resolve()}),
        },
    },fields:library(),P.library({Coins,Surrender}),plans))
end

return function(lib)
    assert(not pcall(P.Cost,"Bad",{balance=balance,ready=function() return true end}))
    assert(not pcall(offers.Pay,"fare",a.actor(),a.actor(),{Coins(0)}))
    assert(not pcall(offers.Pay,"fare",a.actor(),a.actor(),{{resource="unknown",amount=1}}))
    local s=ferry(lib)
    local work=assert(s:submit(1,"Start",{}))
    assert(s:submit(1,"Run",{}))
    local choices=s:pending(1).choices
    assert(#choices==2 and s:record("PaymentMethod",tostring(choices[2])).id=="pass")
    local decline=s:fork()
    assert(decline:decline(1,decline:pending(1)) and decline:get(1,"crossed")==0)
    assert(P.inspectResolution(decline,1,work).status=="declined" and #decline:events("Payment.committed")==0)
    local cash=s:fork()
    assert(cash:answer(1,cash:pending(1),choices[1]))
    assert(cash:get(1,"coins")==0 and cash:get(1,"crossed")==1 and cash:replay():save()==cash:save())
    assert(s:answer(1,s:pending(1),choices[2]))
    s=s:restore(s:save())
    local before=s:save()
    assert(not s:answer(1,s:pending(1),1) and s:save()==before)
    assert(not s:answer(1,s:pending(1),3) and s:save()==before)
    assert(s:answer(1,s:pending(1),2) and s:get(1,"crossed")==1 and s:get(1,"coins")==2)
    local decision=P.inspectResolution(s,1,work)
    local bill=P.inspect(s,1,decision.receipt)
    assert(bill.lines[1].subject==2 and bill.lines[1].operation=="PaySurrender")
    assert(s:get(2,"ticket")==0 and s:replay():save()==s:save())
end
