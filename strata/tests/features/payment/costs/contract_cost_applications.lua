-- Different charges may use a common debit and have equal amounts. Reverse
-- settlement order and waive one charge to disprove positional attribution.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local P=S.Payment
local defs=S.Definitions()
local coins=defs:field("coins","int",4)
local fee=P.Cost("Fee",{balance=coins})
local toll=P.Cost("Toll",{balance=coins,operation=fee.operation})
local graph=S.Symbols.catalog()
local owner=S.Symbols.define("Action","Cross")
local scope=graph:scope(owner)
local _,methods=S.Declaration.linkCosts(scope,{alternatives={
    {id="road",costs={fee(1),toll(1)}},{id="bridge",costs={fee(1),toll(1)}},
}},{fee=fee,toll=toll})
local impostor=P.Cost("Fee",{balance=coins})
C.rejects("foreign cost",impostor.build,impostor,methods[2].costs[1],{origin=a.actor()})
local prices=P.pricing("Gate",{costs={toll,fee},adjust=function(cost)
    if cost==fee then return function() return 0 end end
end})
local bill=prices:plan(methods[2].costs,{payer=a.actor()})
local command=D.command(owner,"",bill.apply)
local book=graph:compile(S.compose({entities={{id=1}},definitions={command}},defs:library(),prices:library()))
local session=require("lua.strata").open(arg[1],book)
assert(session:submit(1,"Cross",{}))
local function inspect(s)
    C.equal("one debit",s:get(1,"coins"),3)
    local node=S.Symbols.describe(s,owner)
    local function check(entry,cost,index)
        local site="methods.bridge.costs."..index
        local app=assert(entry.application,"missing cost application")
        assert(app.owner==owner.id and app.definition==cost.id and app.site==site)
        assert(node.applications[site].values.amount==1)
        local users=S.Symbols.usedBy(s,cost)
        assert(#users==2 and users[1].site=="methods.road.costs."..index)
        assert(users[2].details.application==site)
        assert(s:occurrence(entry.event).application.site==site)
    end
    local paid=P.inspect(s,1,C.only(s,"Payment.committed").receipt)
    check(paid.lines[1],toll,2)
    check(paid.adjustments[1],fee,1)
end
inspect(session)
inspect(C.recover(session))
inspect(session:replay())
