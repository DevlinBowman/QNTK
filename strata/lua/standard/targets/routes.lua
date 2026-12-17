-- Derive choice queries and full or deferred declaration commands from one
-- input plan. Every candidate query stops at the first failed prerequisite.
local a=require("lua.author")
local D=require("lua.standard.definition")
local Context=require("lua.standard.targets.context")
local decision=require("lua.standard.rulebook.decision")
local requirements=require("lua.standard.targets.requirements")
local Declaration=require("lua.standard.declaration")

local function choices(name,params,checks,items,event,term)
    local initial=event and a.empty_events() or a.empty()
    local body={a.let("eligible",true),a.let("items",initial)}
    for _,check in ipairs(checks) do
        body[#body+1]=a.when(a.var("eligible"),{a.assign("eligible",decision.condition(check,check[1]))})
    end
    if term then
        local enough=a.between(term.amount,1,a.count(term.candidates))
        if term.available then enough=a.and_then(enough,term.available) end
        body[#body+1]=a.when(a.var("eligible"),{a.assign("eligible",enough)})
    end
    body[#body+1]=a.when(a.var("eligible"),{a.assign("items",items)})
    body[#body+1]=a.finish(a.var("items"))
    return {kind="query",name=name,params=params,result=event and "event_list" or "list",body=body}
end

local function offer(plan,input,spec,params,checks,context,last,project)
    local defs=spec.definitions
    local terms=plan.payment and plan.payment.bindings
    local term=terms and terms[input.name]
    if term then
        input.waived=spec.route..".waived."..input.name
        defs[#defs+1]=D.query(input.waived,params,"bool",a.eq(term.amount,0))
    end
    input.query=spec.route..".choices."..input.name
    local pool=term and (term.pool or term.candidates) or plan:pool(input,context,nil,nil,true)
    local price=plan.payment and plan.payment.forTarget
    local query=choices(input.query,params,checks,pool,input.kind=="event",term)
    if last then
        query.proposalFor=spec.route
        query.optionalInput=input.kind=="optional_ref"
        query.admission=#query.body
        if project then query=requirements.project(query) end
    end
    defs[#defs+1]=query
    if term then
        checks[#checks+1]=term.check
    else
        local valid=plan:matches(input,context,a.arg(input.name))
        if price then valid=a.and_then(valid,price(a.arg(input.name))) end
        local label=input.policy and input.policy.." target" or input.selector
        checks[#checks+1]={"input."..input.name,valid,parameter=input.name,reason="invalid "..label}
    end
    return params.." "..input.name..":"..(input.kind or "ref")
end

local function route(defs,name,params,checks,commit,values,defers)
    local spec={params=params,requires=checks,apply={a.invoke(commit,unpack(values))}}
    local book=Declaration.route(name,spec)
    book.operation.defers,book.decision.defers=defers,defers
    for _,def in ipairs(book.definitions) do defs[#defs+1]=def end
end

local function commandInputs(plan,direct)
    if not direct or #plan.events==0 then return plan.inputs end
    -- Collect mandatory independent inputs before the optional group. Dependent
    -- events always retain the declared order and cannot use the deferred route.
    local ordered={unpack(plan.fixed)}
    for _,input in ipairs(plan.entities) do ordered[#ordered+1]=input end
    return ordered
end

return function(plan,spec)
    local defs,params=spec.definitions,spec.params or ""
    Context.checkParameters(plan,params)
    local context=spec.context or plan:selectionContext(a.actor())
    local checks,late=requirements.split(plan,spec.requires)
    local direct=plan.direct and #late==0
    local inputs=commandInputs(plan,direct)
    local payment=plan.payment
    if payment and payment.forTarget then
        assert(#inputs==1 and #plan.entities==1 and not plan.direct,"target price requires one explicit subject")
        inputs[1].priced=true
    elseif payment then
        for _,check in ipairs(payment.beforeInputs) do checks[#checks+1]=check end
    end
    local project=spec.project or #late>0 or (payment and payment.forTarget)
    for i,input in ipairs(inputs) do
        params=offer(plan,input,spec,params,checks,context,i==#inputs,project)
        if payment and i==plan.payments then
            for _,check in ipairs(payment.afterInputs) do checks[#checks+1]=check end
        end
    end
    local prefix={}
    for i=1,#checks-#plan.entities do prefix[i]=checks[i] end
    for _,check in ipairs(late) do checks[#checks+1]=check end
    local slots=plan:conversation(context,prefix,false)
    local commit=spec.route..".commit"
    local steps=spec.commit(slots,a.arg("intent"))
    local signature,forwarded=Context.forward(spec,steps)
    local fixed,values=plan:arguments(signature,forwarded,true)
    local procedure=D.procedure(commit,fixed.." intent:list",steps)
    procedure.declaration=spec.owner
    defs[#defs+1]=procedure
    local targets={}
    for i,slot in ipairs(slots) do targets[i]=a.arg(slot.name) end
    values[#values+1]=a.list(unpack(targets))
    route(defs,spec.route,params,checks,commit,values)
    if direct then
        local minimal=plan:arguments(spec.params or "",{},true)
        values[#values]=a.empty()
        route(defs,spec.route..".declare",minimal,prefix,commit,values,spec.route)
    end
    local row=spec.record or {}
    row.route,row.inputs,row.payments=spec.route,inputs,plan.payments
    row.fixed,row.direct=#plan.fixed,direct
    row.inputNames={}
    for _,input in ipairs(inputs) do row.inputNames[input.name]=true end
    return row
end
