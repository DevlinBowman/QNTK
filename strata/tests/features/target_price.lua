-- A fixed fee and a target-dependent price share one input plan. Both
-- quote and admission must read the chosen item's current value.
local S=require("lua.standard")
local a=require("lua.author")
local D=require("lua.standard.definition")
local T=S.Targets
local graph=S.Symbols.catalog()
local fields=S.Definitions()
local tokens=fields:field("tokens","int",0)
local coins=fields:field("coins","int",0)
local price=fields:field("price","int",0)
local ticket=S.Payment.Cost("Ticket",{balance=tokens})
local fee=S.Payment.Cost("Fee",{balance=coins})
local goods=S.Symbols.define("Query","Lots",{result=S.Symbols.define("Concept","Lot")})
local pick=T.bind("item",S.Selection.filter("Offer",goods))
local buy=S.Symbols.define("Action","BuyLot")
local buyLot=T.command(graph,buy,{targets={pick},costs={ticket(1),fee(price)},apply={}})
local game=graph:compile(S.compose({
    entities={{id=1,tokens=2,coins=4},{id=2,price=3},{id=3,price=5}},
    definitions={D.query(goods,"","list",a.list(a.ref(2),a.ref(3)))},
},fields:library(),buyLot))
local s=require("lua.strata").open(arg[1],game)
local route=s:record("Targets",buy.id)
assert(route.inputs[1].priced and not route.direct)
local before=s:save()
local name,items=T.choices(s,1,route,{})
assert(name=="item" and #items==1 and items[1]==2)
assert(not T.submit(s,1,route,{},{}))
assert(not T.submit(s,1,route,{},{item=3}) and before==s:save())
assert(T.submit(s,1,route,{},{item=2}))
assert(s:get(1,"coins")==1 and s:get(1,"tokens")==1)
assert(not T.check(s,1,route,{},{item=2}).ok)
assert(s:save()==s:replay():save())
