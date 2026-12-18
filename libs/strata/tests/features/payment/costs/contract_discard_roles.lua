-- One Discard definition produces the result for both an admission cost and
-- a later effect. Only the debit result may satisfy the payment.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Session=require("lua.strata")
local C=require("tests.contracts.check")
local P,T=S.Payment,S.Timing
local discard=S.Symbols.define("Operation","Discard")
local owner=S.Symbols.define("Action","Trade")
local graph=S.Symbols.catalog()
local scope=graph:scope(owner)
local cost=P.Cost("Fare",{operation=discard,returnsDebit=true,
    candidates=function() return a.list(a.ref(2)) end})
local entry=P.link(scope,{cost(1)},{[cost.name]=cost})[1]
local payer=a.actor()
local term=cost:build(entry,{payer=payer,origin=payer})
local payment=P.All{payer=payer,source=payer,terms={term}}
local bind=scope:application("effects.1",discard,{role="effect"})
bind("effects.1.body","apply")
local effect=scope:lower(a.invoke(discard,a.actor(),a.ref(3)),"effects.1.body")
local profile=T.define{activation=T.Requested,execution=T.Queued,interruption=T.Open,allowance={true}}
local request=S.Declaration.commit{profile=profile,source=payer,payment=payment,
    work={proc="Deliver",controller=payer,args={}}}
local deliver=D.procedure("Deliver","",{a.discard(effect)})
deliver.declaration=owner
local card=a.arg("card")
local op=D.scope(D.procedure(discard,"who:ref card:ref",{
    a.guard(a.get(card,"held"),"missing card"),a.set(card,"held",false),
},"event",a.publish("Dropped",a.arg("who"),card)),"action")
local book=graph:compile(S.compose({entities={{id=1},{id=2,held=true},{id=3,held=true}},
    fields={{"held","bool",false}},definitions={
    D.command(owner,"",request),deliver,op,D.fact("Dropped","who:ref card:ref"),
    D.command("Run","work:event",{a.resolve_at(a.arg("work"))}),
    D.query("Result","call:event","event",a.event_result(discard,a.arg("call"))),
    D.query("Packet","event:event","event",a.packet_of(a.arg("event"))),
}},P.library({cost}),S.Declaration.library(),T.library({Later=profile})))

local function result(s,i,site,role)
    local call=s:events("Discard")[i]
    local drop=s:events("Dropped")[i]
    local effect=s:occurrence(call)
    C.equal("direct result",effect.result,drop)
    C.equal("rule result",s:query(1,"Result",{call}),drop)
    C.equal("operation",effect.symbol,discard.id)
    C.equal("application",effect.application.site,site)
    C.equal("role",effect.application.role,role)
    C.list("action outcomes",s:outcomes(call,"Dropped"),{drop})
    local packet=s:packet_of(call)
    C.equal("rule membership",s:query(1,"Packet",{drop}),packet)
    C.equal("opening",s:occurrence(packet).application.site,site)
    C.equal("subject",s:inputsAt(drop,"Dropped").card,i+1)
    return drop,packet
end

local function check(s,w)
    local d=S.Declaration.inspect(s,1,"work",w)
    local bill=P.inspect(s,1,d.payment)
    local paid,charge=result(s,1,"costs.1","cost")
    local later,effectPacket=result(s,2,"effects.1","effect")
    assert(charge~=effectPacket and charge~=d.packet and effectPacket~=d.packet)
    C.equal("payment cause",bill.cause,d.request)
    C.equal("only one charge",#bill.lines,1)
    C.equal("only the first result paid",bill.lines[1].debit,paid)
    C.equal("receipt membership",s:packet_of(bill.lines[1].event),charge)
    C.equal("admission precedes resolution",s:work_of(paid),0)
    C.equal("effect work",s:work_of(later),w)
    C.equal("no second obligation",#s:events("Payment.Discard.paid"),1)
    C.equal("paid card",s:get(2,"held"),0)
    C.equal("effect card",s:get(3,"held"),0)
end

local s=Session.open(arg[1],book)
C.command(s,1,"Trade",{})
local w=C.only(s,"Declaration.pushed").work
C.equal("waiting for effect",s:get(3,"held"),1)
s=C.recover(s)
C.command(s,1,"Run",{w})
for _,host in ipairs({s,C.recover(s),s:replay()}) do check(host,w) end
