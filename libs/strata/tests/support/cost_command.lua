-- Assemble two commands that spend the same currency. A paid ticket is
-- a typed input, survives a suspended choice and has its own receipt.
local S=require("lua.standard")
local Session=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local P,T=S.Payment,S.Targets
local define=S.Symbols.define
local fields=S.Definitions()
local balance=fields:field("coins","int",0)
local unused=fields:field("unused","bool",false)
local Coins=P.Cost("Coins",{balance=balance})
local Ticket=define("Concept","Ticket")
local Surrender=P.Cost("Surrender",{
    product=Ticket,candidates=function() return a.lookup(unused,true) end,
    debit=function(_,item) return {a.set(item,unused,false)} end,
})
local stops=define("Selector","Stops",{query=define("Query","Stations"),result=define("Concept","Stop")})
local Trip=define("Action","Trip")
local Fare=define("Action","Fare")

local function build()
    local graph=S.Symbols.catalog()
    local paid=Surrender("ticket")
    local stop=T.bind("stop",stops)
    local trip=T.command(graph,Trip,{
        costs={Coins(2),paid},targets={stop},
        apply={a.set(stop,"used",paid.product)},
    })
    local fare=T.command(graph,Fare,{costs={Coins(1)},targets={},apply={}})
    return graph:compile(S.compose({
        fields={{"used","ref",1}},
        entities={{id=1,coins=2},{id=2,unused=true},{id=3},{id=4}},
        definitions={D.query(stops.query,"","list",a.list(a.ref(3),a.ref(4)))},
    },fields:library(),trip,fare))
end

-- An optional method offered during resolution uses no explicit payment
-- library. It can also share a preinstalled currency with a second method.
local function later(lib,preinstalled)
    local graph=S.Symbols.catalog()
    local offers=P.offers()
    local options=offers.Methods{
        {id="cash",costs={Coins(2)}},
        {id="ticket",costs={Surrender()}},
    }
    local pay=offers.Payment("fare",a.controller(),a.controller(),options,true)
    local trip=T.command(graph,Trip,{targets={},apply={
        a.let("paid",pay),
        a.when(offers.Paid(a.var("paid")),{a.set(a.controller(),"boarded",true)}),
    }})
    local setup={entities={{id=1,coins=2},{id=2,unused=true}},fields={{"boarded","bool",false}}}
    local fixed=preinstalled and P.library{Coins} or {}
    local game=graph:compile(S.compose(setup,fields:library(),fixed,trip))
    assert(#setup.entities==2 and #game.entities==4)
    local s=Session.open(lib,game)
    local record=s:record("Targets",Trip.id)
    assert(T.submit(s,1,record,{},{}))
    local offer=s:pending(1)
    assert(offer and #offer.choices==2 and not s:pending(2))
    -- An ordinary payment suspends the running work. Only target offers
    -- carry an explicit link granting authority over the proposed work.
    local work=s:work_of(s:event(offer.id))
    assert(work~=0 and not offer.work)
    local declined=s:fork()
    assert(declined:decline(1,declined:pending(1)) and declined:get(1,"boarded")==0)
    local no=P.inspectResolution(declined,1,work)
    assert(no.status=="declined" and not no.receipt)
    s=s:restore(s:save())
    assert(s:answer(1,s:pending(1),offer.choices[1]))
    assert(s:get(1,"boarded")==1 and s:get(1,"coins")==0 and s:get(2,"unused")==1)
    local yes=P.inspectResolution(s,1,work)
    assert(yes.status=="paid" and yes.symbol and yes.symbol==no.symbol)
    local offerSymbol=S.Symbols.describe(s,yes.symbol)
    local charge=P.inspect(s,1,yes.receipt).lines[1].application
    assert(charge.owner==yes.symbol and charge.site=="methods.cash.costs.1" and charge.definition==Coins.id)
    assert(offerSymbol.contract.prompt=="fare" and offerSymbol.contract.methods[2].costs[1].resource=="surrender")
    assert(s:save()==s:replay():save())
end

local function repeated(lib)
    local graph=S.Symbols.catalog()
    local pay=P.offers().Payment("fare",a.controller(),a.controller(),{Coins(1)},true)
    local trip=T.command(graph,Trip,{apply={a.discard(pay),a.discard(pay)}})
    local book=graph:compile(S.compose({entities={{id=1,coins=2}}},fields:library(),trip))
    local s=Session.open(lib,book)
    assert(T.submit(s,1,s:record("Targets",Trip.id),{},{}))
    local ask=s:pending(1)
    local work=s:work_of(s:event(ask.id))
    assert(s:decline(1,ask))
    local first=P.inspectResolution(s,1,work)
    assert(first.status=="declined" and first.symbol)
    s=s:restore(s:save())
    assert(s:answer(1,s:pending(1),1))
    local last=P.inspectResolution(s,1,work)
    assert(last.status=="paid" and last.step~=first.step and last.symbol==first.symbol)
    assert(P.inspectStep(s,1,first.step).event==first.event)
    assert(P.inspectStep(s,1,last.step).receipt==last.receipt)
    assert(not P.inspectStep(s,1,work))
    assert(s:get(1,"coins")==1 and s:save()==s:replay():save())
end

local function invalid()
    assert(not pcall(P.Cost,"Bad",{balance=balance,as="resource"}))
    local ticket=Surrender("voucher")
    assert(ticket.product.result==Ticket and not ticket.card)
    local impostor=P.Cost("Coins",{balance=balance})
    local offers=P.offers{coins=Coins}
    assert(not pcall(offers.Pay,"fare",a.actor(),a.actor(),{impostor(1)}))
    local function rejects(spec)
        assert(not pcall(T.command,S.Symbols.catalog(),Trip,spec))
    end
    rejects{targets={},costs={Coins(1)},payment={},apply={}}
    rejects{targets={},costs={Coins(1),impostor(1)},apply={}}
    rejects{targets={},costs={Surrender("seat"),Surrender("seat")},apply={}}
    local foreign=Surrender("ticket")
    rejects{targets={},costs={Surrender("ticket")},apply={a.set(foreign.product,unused,false)}}
end

return function(lib)
    invalid()
    repeated(lib)
    later(lib,false)
    later(lib,true)
    local s=Session.open(lib,build())
    local record=s:record("Targets",Trip.id)
    local before=s:save()
    assert(not T.submit(s,1,record,{},{ticket=3,stop=4}))
    assert(not T.check(s,2,record,{},{ticket=2,stop=4}).ok and s:save()==before)
    assert(T.submit(s,1,record,{},{ticket=2}))
    local work=s:pending(1).work
    s=s:restore(s:save())
    assert(s:answer(1,s:pending(1),4))
    assert(s:get(4,"used")==2 and s:get(1,"coins")==0 and s:get(2,"unused")==0)
    local declaration=S.Declaration.inspect(s,1,"work",work)
    local bill=P.inspect(s,1,declaration.payment)
    assert(bill.lines[1].operation==Coins.operation.name and bill.lines[2].subject==2)
    assert(bill.lines[2].symbol==Surrender.operation.id)
    assert(P.products(s,work,record).ticket.subject==2)
    assert(S.Symbols.describe(s,Trip).bindings.ticket.type==Ticket.id)
    assert(#S.Symbols.usedBy(s,Coins)==2)
    assert(not T.submit(s,1,s:record("Targets",Fare.id),{},{}))
    assert(s:save()==s:replay():save())
end
