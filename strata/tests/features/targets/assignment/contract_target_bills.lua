-- A price read from the chosen target must agree across discovery, probing
-- and the actual debit. A second purchase sees the remaining budget.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local P,T=S.Payment,S.Targets
local one=a.ref(1)
local account=S.Resource.define("Budget",{initial=5,minimum=1,paid=function(who,n)
    return {a.emit("Spent",who,n)}
end})
local fee=P.Cost("Fee",{resource=account})
local graph=S.Symbols.catalog()
local scope=graph:scope(S.Symbols.define("Action","Buy"))
local defs=S.Definitions()
local price=defs:field("price","int",0)
local goods=S.Symbols.define("Query","Goods",{result=S.Symbols.define("Concept","Item")})
local offer=S.Selection.filter("Offer",goods)
local item=T.bind("item",offer)
local linked=P.link(scope,{fee(price)})
C.equal("target field",linked[1].targetField,"price")
local records=graph:records()
local uses=records.SymbolUsers["1."..price.id]
assert(uses[1].details.application=="costs.1" and uses[1].details.role=="quantity")
assert(records.Symbol["Action.Buy"].applications["costs.1"].values.amount.expression=="get")
local tariff=P.pricing("Shop",{costs={fee},adjust=function() end,
    authority=function() return {{"buyer",a.eq(a.actor(),one)}} end,
})
local function quote(target)
    return tariff:plan(linked,{payer=a.actor(),target=target})
end
local function canBuy(target)
    local valid=true
    for _,check in ipairs(quote(target).requires) do valid=a.both(valid,check[2]) end
    return valid
end
local function plan(targets,defer)
    return T.define{targets=targets,payment={forTarget=canBuy},defer=defer,
        viewpoint=function(origin) return {origin=origin,source=origin} end}
end
local definitions={
    D.query(goods,"","list",a.list(a.ref(2),a.ref(3),a.ref(4))),
    D.fact("Spent","who:ref amount:int"),
}
local function install(p)
    return p:install{route="Buy",definitions=definitions,context={origin=one,controller=a.actor()},
        commit=function(_,intent) return quote(a.nth(intent,1)).apply end}
end
for _,bad in ipairs({plan({},false),plan({item},true),plan({item,T.bind("other",offer)},false)}) do
    local ok,why=pcall(install,bad)
    C.equal("reject ambiguous target price",ok,false)
    assert(why:find("target price requires one explicit subject",1,true))
end
local purchase=plan({item},false)
local route=install(purchase)
definitions[#definitions+1]=D.query("CanShop","","bool",purchase:available{origin=one,controller=a.actor()})
local game=S.compose({entities={{id=1},{id=2,price=2},{id=3,price=4},{id=4,price=5}},
    definitions=definitions},account,defs:library(),offer:build(),tariff:library())
local s=require("lua.strata").open(arg[1],game)
local function choices(actor,expected)
    local name,items=T.choices(s,actor,route,{})
    C.equal("priced input",name,"item")
    C.list("affordable offers",items,expected)
    C.equal("affordable subject exists",s:query(actor,"CanShop",{}),#expected>0 and 1 or 0)
    for id=2,4 do
        local allowed=false
        for _,value in ipairs(expected) do if value==id then allowed=true end end
        local before=s:save()
        C.equal("priced preview",T.check(s,actor,route,{},{item=id}).ok,allowed)
        if not allowed then C.equal("refused purchase",T.submit(s,actor,route,{},{item=id}),nil) end
        C.unchanged("no rejected debit",s,before)
    end
end
choices(2,{})
choices(1,{2,3})
assert(T.submit(s,1,route,{},{item=2}))
s=C.recover(s)
C.equal("price actually spent",C.only(s,"Spent").amount,2)
C.equal("remaining budget",s:get(1,"Budget"),3)
choices(1,{2})
assert(T.submit(s,1,route,{},{item=2}))
choices(1,{})
C.equal("protected balance",s:get(1,"Budget"),1)
C.recover(s)
