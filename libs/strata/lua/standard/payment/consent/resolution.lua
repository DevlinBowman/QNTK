-- Resolve an existing payment plan within an ability. Capture who was asked
-- before suspension and check the live terms again before committing a debit.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local selection=require("lua.standard.selection")
local periods=require("lua.standard.payment.consent.periods")
local Symbol=require("lua.symbol")
local signature=require("lua.inputs").signature
local M={}

local function authority(plan)
    return {a.guard(a.eq(a.id(plan.payer),a.var("payerId")),"payer changed"),
        a.guard(a.eq(a.id(plan.source),a.var("sourceId")),"payment source changed")}
end

local function confirm(steps,name,spec,ready)
    local plan=spec.plan
    local commit=authority(plan)
    if spec.optional then
        if plan.choice then
            steps[#steps+1]=a.let("consent.option",plan.choice)
            commit[#commit+1]=a.guard(a.eq(a.var("consent.option"),plan.choice),"payment option changed")
        end
        periods.bind(plan,steps,commit,nil,ready)
        for _,step in ipairs(selection.confirm(spec.prompt or name,plan.payer,"accepted",ready)) do
            steps[#steps+1]=step
        end
        commit[#commit+1]=a.guard(ready,"payment no longer available")
    else
        steps[#steps+1]=a.let("accepted",ready)
    end
    for _,step in ipairs(plan.capture("receipt")) do commit[#commit+1]=step end
    steps[#steps+1]=a.when(a.var("accepted"),commit)
end

local function choose(steps,name,spec)
    local plan,prompt=spec.plan,spec.prompt or name
    assert(plan.available and plan.select,"direct choice requires named payment methods")
    steps[#steps+1]=a.let("accepted",false)
    steps[#steps+1]=a.let("methods",plan.available)
    local pool=a.var("methods")
    local any=a.lt(0,a.count(pool))
    local question=a.choose(prompt,plan.payer,pool)
    local commit=authority(plan)
    if spec.optional then periods.bind(plan,steps,commit,pool) end
    for _,step in ipairs(plan.select("receipt",a.var("selected"))) do commit[#commit+1]=step end
    commit[#commit+1]=a.assign("accepted",true)
    if spec.optional then
        steps[#steps+1]=a.when(any,{a.may("selected",question,commit)})
        steps[#steps+1]=a.when(a.negate(any),{a.may("none",a.prompt(prompt,plan.payer,1,0),{})})
    else
        -- Freeze required offers while waiting so a mandatory choice cannot
        -- be stranded by an interrupt that invalidates every offered method.
        local pick=a.exclusive({a.assign("selected",a.forced(question))})
        steps[#steps+1]=a.when(any,{a.let("selected",a.nth(pool,1)),pick,unpack(commit)})
    end
end

-- Plans address arguments by name. A wrapper may carry additional context
-- or change the order while retaining every input consumed by the plan.
local function parameters(plan,params)
    if not params then return plan.params or "" end
    local types={}
    for key,kind in signature(params) do types[key]=kind end
    for key,kind in signature(plan.params) do
        assert(types[key]==kind,"payment plan expects "..key..":"..kind)
    end
    return params
end

function M.declare(reference,spec)
    local name=Symbol.name(reference,"Payment")
    local plan=assert(spec.plan)
    local params=parameters(plan,spec.params)
    assert(spec.optional==nil or type(spec.optional)=="boolean","expected optional payment flag")
    assert(plan.payer and plan.source,"expected a complete payment plan")
    local args={}
    for _,key in ipairs(D.parameters(params)) do args[#args+1]=a.arg(key) end
    assert(spec.direct==nil or type(spec.direct)=="boolean","expected direct choice flag")
    local steps={a.let("receipt",a.opening()),a.let("payerId",a.id(plan.payer)),
        a.let("sourceId",a.id(plan.source)),a.let("step",a.anchor())}
    local checks=R.assessment(reference,params,plan.requires)
    if spec.direct then choose(steps,name,spec) else confirm(steps,name,spec,checks.allowed(unpack(args))) end
    local accepted=a.var("accepted")
    local decision=a.publish("Payment.decision",a.work_of(a.var("step")),a.var("step"),
        a.var("payerId"),a.var("sourceId"),a.var("receipt"),accepted,spec.optional or false)
    steps[#steps+1]=a.let("decision",decision)
    if not spec.optional then steps[#steps+1]=a.require_available(accepted,"no affordable options") end
    assert(spec.result==nil or spec.result=="decision","expected decision result")
    local kind,value="bool",accepted
    if spec.result then kind,value="event",a.var("decision") end
    local operation=D.export(D.procedure(name,params,steps,kind,value))
    if Symbol.is(reference) then operation.declaration=reference end
    local payment=D.compose(checks,{definitions={operation}})
    payment.allowed=checks.allowed
    payment.invoke=D.invoker(operation)
    return payment
end

local function describe(s,event)
    if event==0 then return end
    local decision=s:inputsAt(event,"Payment.decision")
    local optional=decision.optional==1
    local _,name,symbol=s:inputsAt(decision.step)
    return {event=event,work=decision.work,step=decision.step,name=name,symbol=symbol,
        payer=decision.payer,source=decision.source,receipt=decision.receipt~=0 and decision.receipt or nil,
        optional=optional,status=decision.paid==1 and "paid" or optional and "declined" or "unavailable"}
end

function M.inspect(s,actor,work,ordinal)
    return describe(s,s:query(actor,"Payment.decisionByWork",{work,ordinal or 1}))
end

-- When one effect asks the same question twice, the step remains stable
-- while the ordinal of the first decision changes.
function M.inspectStep(s,actor,step)
    return describe(s,s:query(actor,"Payment.decisionByStep",{step}))
end

return M
