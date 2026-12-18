-- Refuse foreign declarations even when names match. Each offer owns
-- distinct method entities while repeated method names share one code.
local a=require("lua.author")
local S=require("lua.standard")
local C=require("tests.contracts.check")
local P=S.Payment
local defs=S.Definitions()
local coins=defs:field("coins","int",3)
local price=P.Cost("Coins",{balance=coins})
local bindings=require("lua.standard.payment.costs.bindings")
C.equal("named cost",bindings.resolve({resource=price.name},{[price.name]=price}),price)
local offerBook=require("lua.standard.payment.offers.registration")
local empty=offerBook.compile({},{})
C.equal("empty method index",next(empty.records.PaymentMethod),nil)
local setup={definitions={},records={}}
local extension=require("lua.standard.payment.library").install(setup,{offers={},costs={}})
C.equal("implicit roster",#extension.entities,0)
C.equal("source untouched",setup.entities,nil)
local other=P.Cost("Coins",{balance=coins})
local thing=S.Symbols.define("Concept","Thing")
local function surrender(alias)
    return P.Cost("Item",{product=thing,as=alias,
        candidates=function() return a.entities() end,debit=function() return {} end})
end
local item=surrender("piece")
local op=P.Cost("Use",{ready=function() return true end,debit=function() return {} end})
local one=a.ref(1)
local ctx={payer=one,source=one,origin=one}
local function bad(term,reason)
    C.rejects(reason,item.build,item,term,ctx)
end
bad(price(1),"wrong cost type")
bad({resource="item",baseQuery="Read"},"invalid quoted resource")
bad({resource="item",targetField="n"},"invalid target-priced resource")
C.equal("default operation",op:build(op(),ctx).kind,"operation")
C.equal("cost receipt",P.events(price).fact,P.events(price.operation).fact)
local function link(term,reason)
    local graph=S.Symbols.catalog()
    local scope=graph:scope(S.Symbols.define("Action","Pay"),{})
    C.rejects(reason,P.link,scope,{term},{coins=price,item=item})
end
link(other(1),"foreign cost")
local typo=price(1)
typo.amout=2
link(typo,"unknown cost field")
C.rejects("unknown cost field",P.offers().Pay,"Charge",one,one,{typo})
local conflict=item("input")
conflict.piece=thing
link(conflict,"conflicting cost bindings")
local product=item("input")
product.bind="other"
link(product,"invalid product")
local invalid=item("input")
invalid.product,invalid.piece=thing,thing
link(invalid,"invalid product")
link(item(nil,coins),"expected integer target price")
C.rejects("expected a payment binding name",P.Selection,{bind=1,candidates=a.entities()})
local waived=P.Selection{subject=one,operation="Pay",selected=one,amount=0,waived=true,candidates=a.empty()}
C.rejects("incompatible payment operation",P.All,{payer=one,source=one,terms={
    waived,P.Resource{operation="Pay",balance=3,subject=one,amount=1},
}})
local offer=P.offers()
local methods=offer.Methods({{id="low",costs={price(1)}},{id="high",costs={price(2)}}})
local graph=S.Symbols.catalog()
local buy=S.Symbols.define("Action","Buy")
local action=S.Targets.command(graph,buy,{targets={},costs={},apply={
    offer.Pay("First",one,one,methods),offer.Pay("Second",one,one,methods),
}})
local setup=S.compose({entities={{id=1}}},defs:library(),action,S.Declaration.library())
local book=graph:compile(setup)
C.equal("original roster",#setup.entities,1)
C.equal("distinct methods",#book.entities,5)
local s=require("lua.strata").open(arg[1],book)
assert(S.Targets.submit(s,1,s:record("Targets",buy.id),{},{}))
local first=assert(s:pending(1))
local low=first.choices[1]
assert(s:answer(1,first,low))
local second=assert(s:pending(1))
assert(second.choices[1]~=low)
C.equal("same method code",s:get(low,"paymentMethod"),s:get(second.choices[1],"paymentMethod"))
assert(s:answer(1,second,second.choices[2]))
C.equal("both paid",s:get(1,"coins"),0)
C.recover(s)
