-- Shared machinery must leave two independently authored custody transfers
-- addressable, including their nested charges and both directions of use.
local S=require("lua.standard.symbols")
local graph=S.catalog()
local owner=S.define("Program","Route")
local scope=graph:scope(owner)
local transfer=S.define("Action","TransferCustody")
local deliver=S.define("Operation","Deliver")
local reroute=S.define("Operation","Reroute")
local fee=S.define("Cost","Fee",{literals={amount="integer"}})
local credit=S.define("Fact","Delivered")

for i,symbol in ipairs({deliver,reroute}) do
    local site="route."..i
    local bind=scope:application(site,symbol)
    bind(site..".body","perform")
    local charge=scope:application(site..".fee",fee,{parent=site,role="price",values={amount=i}})
    charge(site..".body.paid","payer")
    scope:lower({action=transfer,publish=i==1 and credit or nil,paid=transfer},site..".body")
end

local records=graph:records()
local node=records.Symbol[owner.id]
local users=records.SymbolUsers["1."..transfer.id]
assert(#users==4)
for i,site in ipairs({"route.1","route.2"}) do
    local operation,payment=users[2*i-1],users[2*i]
    assert(operation.details.application==site and operation.details.role=="perform")
    local child=node.applications[payment.details.application]
    assert(child.parent==site and child.values.amount==i and child.definition==fee.id)
end
local receipts=records.SymbolUsers["1."..credit.id]
assert(#receipts==1 and receipts[1].details.application=="route.1")
assert(not pcall(scope.application,scope,"route.1",deliver))
assert(not pcall(scope.application,scope,"extra",fee,{parent="unknown",values={amount=1}}))
assert(not pcall(scope.application,scope,"extra",fee,{values={amount=1.5}}))
assert(not pcall(scope.application,scope,"extra",fee,{values={amount=3,other=true}}))
assert(not pcall(scope.application,scope,"extra",fee))
assert(not node.applications.extra)

-- Skip the first of two identical calls. Order and argument matching would
-- both misattribute the remaining occurrence to the first application.
local a=require("lua.author")
local D=require("lua.standard.definition")
local Session=require("lua.strata")
-- A second claimant must identify both sites without replacing the first.
local function collision(bind)
    local valid,issues=Session.check(arg[1],bind)
    assert(not valid and #issues==1)
    local row=issues[1]
    assert(row.phase=="bind" and row.application.owner==owner.id)
    assert(row.application.definition==reroute.id and row.conflict.definition==deliver.id)
    assert(row.message:find(reroute.id,1,true) and row.message:find(deliver.id,1,true))
    return row
end
local duplicate=collision(function() scope:application("route.1",reroute) end)
assert(duplicate.application.site=="route.1" and duplicate.conflict.site=="route.1")
local claim=scope:application("alternate",reroute,{role="alternative",parent="route.2"})
local overlap=collision(function() claim("route.1.body","perform") end)
assert(overlap.application.parent=="route.2" and overlap.application.role=="alternative")
assert(overlap.application.site=="alternate" and overlap.conflict.site=="route.1")
assert(overlap.conflict.argument=="route.1.body")
claim("other.body","perform")

local function build()
    local first=a.when(a.arg("first"),{a.invoke(transfer)})
    local second=a.invoke(transfer)
    local body={scope:lower(first,"route.1.body.optional"),scope:lower(second,"route.2.body.required")}
    local route=D.command("Run","first:bool",body)
    route.declaration=owner
    local spec={entities={{id=1}},definitions={route,D.procedure(transfer,"",{})}}
    spec.records=graph:records(spec)
    return spec
end

local function verify(s)
    local events=s:events(transfer.name)
    assert(#events==1)
    local hit=s:occurrence(events[1])
    assert(hit.application.site=="route.2" and hit.application.definition==reroute.id)
    assert(hit.application.owner==owner.id)
    local trace=S.explain(s,events[1])
    assert(trace.operation.application.site=="route.2")
    assert(not trace.calls[#trace.calls].application)
end

local spec=build()
local session=Session.open(arg[1],spec)
assert(session:submit(1,"Run",{0}))
verify(session)
verify(session:fork())
verify(session:restore(session:save()))
verify(session:replay())
local bad=spec.definitions[1].body[2].sourceUse
bad.owner="Program.Foreign"
assert(not pcall(Session.open,arg[1],spec))
