-- A converted parameter survives reuse without repeated normalization.
-- Two identical calls must retain different application identities in Strata.
local Q = require("qntk")
local S = require("lua.standard.symbols")
local a = require("lua.author")
local D = require("lua.standard.definition")
local conversions = 0
local function hundredths(value)
    conversions = conversions+1
    return value*100
end

local Ship = S.define("Operation","Ship")
local Work = Q.Action "Work" {amount=Q.Parameter.integer(0,9)}
local Carry = Work:define "Carry" {
    weight=hundredths,
    build=function(use)
        assert(use.weight==200)
        return a.invoke(Ship,S.argument(use.definition,"amount"))
    end,
}
local Job = Q.Concept "Job" {steps=Q.Parameter.many(Work.check)}
local use = Carry {weight=2,amount=3}
local job = Job "Delivery" {steps={use,use}}
local copy = job.steps
copy[1].amount = 1
assert(not pcall(Job "Changed",{steps=copy}))
local route = Job "Repeated" {steps=job.steps}
local graph = S.catalog()
local parts = Work:compose(route,"steps",{},graph:scope(route))
assert(conversions==1 and route.steps[1].weight==200)
local command = D.command("Run","",{a.when(false,{parts[1]}),parts[2]})
command.declaration = route
local book = graph:compile {
    entities={{id=1}},definitions={command,D.procedure(Ship,"amount:int",{})},
}
local session = Q.strata.open(arg[1],book)
assert(session:submit(1,"Run",{}))
local function verify(s)
    local events = s:events("Ship")
    assert(#events==1)
    local hit = s:occurrence(events[1])
    assert(hit.application.site=="steps.2" and hit.application.owner==route.id)
    local actual = S.describe(s,route).applications[hit.application.site]
    assert(actual.values.amount==hit.inputs.amount and actual.reads.amount[1]=="steps.2.inputs.1")
    assert(S.explain(s,events[1]).operation.application.site=="steps.2")
end
verify(session)
verify(session:restore(session:save()))
verify(session:replay())
local function price(builder)
    local Charge = Work:define "Charge" {build=builder}
    local policy = Job "Policy" {steps={Charge {amount=7}}}
    local graph = S.catalog()
    local parts = Work:compose(policy,"steps",{},graph:scope(policy))
    local command = D.command("Pay","",{parts[1].debit})
    command.declaration = policy
    return graph:compile {
        entities={{id=1}},definitions={command,D.procedure(Ship,"amount:int",{})},
    }
end

local function missing(builder)
    local ok,why = pcall(price,builder)
    assert(not ok and tostring(why):find("Policy.steps.1.amount",1,true),tostring(why))
end

missing(function() return {debit=a.invoke(Ship,3)} end)
missing(function(use) return {debit=a.invoke(Ship,use.amount)} end)
missing(function(_,_,derive)
    return {debit=a.invoke(Ship,3),unused=derive("amount")}
end)

local adjusted = price(function(_,_,derive)
    return {debit=a.invoke(Ship,a.sub(derive("amount"),4))}
end)
local paid = Q.strata.open(arg[1],adjusted)
assert(paid:submit(1,"Pay",{}))
local function checkPrice(s)
    local actual = s:occurrence(s:events("Ship")[1])
    local app = S.describe(s,actual.application.owner).applications[actual.application.site]
    assert(app.values.amount==7 and actual.inputs.amount==3)
    assert(app.reads.amount[1]=="steps.1.debit.inputs.1.inputs.1")
end
checkPrice(paid)
checkPrice(paid:restore(paid:save()))
checkPrice(paid:replay())
-- The application history indexes executions. A grouped pair, repeated
-- twice, contributes two openings. A directly queued operation contributes one.
local function packetHistory()
    local Trace = require("inspector.strata.trace")
    local Task = Q.Action "Task" {}
    local Pair = Task:define "Pair" {build=function()
        return {a.invoke(Ship,1),a.invoke(Ship,2)}
    end}
    local Later = Task:define "Later" {build=function() return a.queue(a.actor(),Ship,3) end}
    local Plan = Q.Concept "Plan" {jobs=Q.Parameter.many(Task.check)}
    local plan = Plan "Schedule" {jobs={Pair{},Later{}}}
    local catalog = S.catalog()
    local steps = Task:compose(plan,"jobs",{},catalog:scope(plan))
    local submit = D.command("Schedule","",{a.times(2,steps[1]),steps[2]})
    submit.declaration = plan
    local spec = catalog:compile{entities={{id=1}},definitions={
        submit,D.procedure(Ship,"amount:int",{}),
    }}
    local s = Q.strata.open(arg[1],spec)
    assert(s:submit(1,"Schedule",{}))
    local trace = Trace.new(s,{Definitions={}})
    assert(not trace:index())
    local sites = trace.applications[plan.id]
    assert(#sites["jobs.1"]==2 and #sites["jobs.2"]==1)
    assert(s:entry(sites["jobs.1"][1]).kind=="packet")
    assert(s:entry(sites["jobs.2"][1]).kind=="enqueue")
end
packetHistory()
print("Normalized uses, application history and skipped identical applications passed")
