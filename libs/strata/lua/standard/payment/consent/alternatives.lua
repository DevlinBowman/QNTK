-- Share each option's native action predicate between explicit selection and
-- automatic offers. Only the chosen plan can reserve subjects and spend.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local sequence=require("lua.sequence")
local compilePlan=require("lua.standard.payment.settlement.plan")
local unpackValues=table.unpack or rawget(_G,"unpack")

-- Each option returns its own receipt through the native call stack. A nested
-- payment in an after-rule cannot replace the selected method's result.
local result="payment.selectedReceipt"
local function receipt(name,params,steps)
    table.insert(steps,1,a.let(result,a.opening()))
    return D.procedure(name..".pay",params,steps,"event",a.var(result))
end

local function branch(spec,option,index)
    local authority={unpackValues(sequence(spec.authority or {},"payment authority"))}
    if option.terms then
        for key in pairs(option) do assert(key=="terms" or key=="authority","unknown method field") end
        for _,check in ipairs(sequence(option.authority or {},"method authority")) do
            authority[#authority+1]=check
        end
    end
    local method=spec.methods and assert(spec.methods[index],"expected one method per option")
    return compilePlan{payer=spec.payer,source=spec.source,authority=authority,method=method,
        terms=option.terms or option,committed=spec.committed}
end

local function branches(name,spec)
    local args,plans,options={},{},{}
    for _,key in ipairs(D.parameters(spec.params)) do args[#args+1]=a.arg(key) end
    for index,terms in ipairs(sequence(spec.options,"payment alternatives")) do
        local op=name..".option."..index
        local plan=branch(spec,terms,index)
        plan.params,plan.public=spec.params or "",false
        plan.apply=plan.capture(result)
        table.insert(plan.apply,1,a.let(result,a.opening()))
        plan.result,plan.value="event",a.var(result)
        plans[index]=R.action(op,plan)
        local action=plans[index]
        action.operation.declaration=require("lua.standard.payment.costs.bindings").owner(terms.terms or terms)
        options[index]={allowed=action.allowed(unpackValues(args)),pay=action.invoke(unpackValues(args)),periods=plan.periods}
    end
    assert(#options>0,"empty payment alternatives")
    return plans,options,args
end

local function explicit(name,spec,options)
    local choice=a.var("payment.option")
    local capture=a.let("payment.option",spec.choice)
    local valid=a.both(a.lt(0,choice),a.negate(a.lt(#options,choice)))
    local query={capture,a.let("allowed",false)}
    local apply={capture,a.guard(valid,"invalid payment option")}
    for index,option in ipairs(options) do
        local selected=a.eq(choice,index)
        query[#query+1]=a.when(selected,{a.assign("allowed",option.allowed)})
        apply[#apply+1]=a.when(selected,{a.assign(result,option.pay)})
    end
    query[#query+1]=a.finish(a.var("allowed"))
    local params=spec.params or ""
    local allowed={kind="query",name=name..".allowed",params=params,result="bool",body=query}
    return {allowed=allowed,pay=receipt(name,params,apply)}
end

-- The ordinary method picker and a combined consent-and-method question
-- both execute the chosen action, including its live, method-specific guards.
local function selected(options,methods,choice,key)
    local steps={}
    for index,option in ipairs(options) do
        steps[index]=a.when(a.eq(choice,methods[index]),{a.assign(key,option.pay)})
    end
    return steps
end

local function automatic(name,spec,options,args)
    local methods=sequence(spec.methods,"payment method references")
    assert(#methods==#options,"expected one method per option")
    local pool,choice=a.var("methods"),a.var("choice")
    local params=spec.params or ""
    local offer={a.let("methods",a.empty())}
    local choices={kind="query",name=name..".options",params=params,result="list",body=offer}
    local available=a.invoke(choices.name,unpackValues(args))
    local apply={
        a.let("methods",available),a.guard(a.lt(0,a.count(pool)),"no affordable payment"),
        a.let("choice",a.nth(pool,1)),
        a.when(a.lt(1,a.count(pool)),{
            a.exclusive({a.assign("choice",a.choose(name..".method",spec.payer,pool))}),
        }),
    }
    local registered={}
    for index,option in ipairs(options) do
        local method=methods[index]
        assert(method.op=="ref" and not registered[method.value],"expected distinct method references")
        registered[method.value]=true
        offer[#offer+1]=a.when(option.allowed,{a.assign("methods",a.append(pool,method))})
    end
    for _,step in ipairs(selected(options,methods,choice,result)) do apply[#apply+1]=step end
    offer[#offer+1]=a.finish(pool)
    local allowed=D.query(name..".allowed",params,"bool",a.lt(0,a.count(available)))
    return {choices=choices,allowed=allowed,pay=receipt(name,params,apply)}
end

return function(name,spec)
    assert((spec.choice~=nil)~=(spec.methods~=nil),"supply either a choice or method references")
    local plans,options,args=branches(name,spec)
    local calls=spec.choice and explicit(name,spec,options) or automatic(name,spec,options,args)
    local params=spec.params or ""
    local pay=a.invoke(calls.pay.name,unpackValues(args))
    local operation=D.procedure(name,params,{a.discard(pay)})
    local defs={calls.allowed,calls.pay,operation}
    if calls.choices then table.insert(defs,1,calls.choices) end
    local library=D.compose({definitions=defs},unpackValues(plans))
    library.params,library.choice=params,spec.choice
    library.payer,library.source=spec.payer,spec.source
    library.invoke,library.allowed=D.invoker(operation),D.invoker(calls.allowed)
    library.periods=require("lua.standard.payment.consent.periods").options(options,spec)
    library.requires={{"payment",library.allowed(unpackValues(args)),reason="unavailable payment"}}
    if spec.methods then
        library.options=D.invoker(calls.choices)
        library.available=library.options(unpackValues(args))
        library.select=function(key,choice) return selected(options,spec.methods,choice,key) end
    end
    library.capture=function(key) return {a.assign(key,pay)} end
    return library
end
