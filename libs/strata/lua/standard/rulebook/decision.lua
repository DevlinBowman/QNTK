-- Compile one ordered set of requirements into a pure decision and
-- committing checks. Only successful proposals spend reserved permissions.
local unpackValues=table.unpack or rawget(_G,"unpack")
local sequence=require("lua.sequence")
local D=require("lua.standard.definition")
local Symbols=require("lua.standard.symbols")
local a=require("lua.author")
local permissions=require("lua.standard.rulebook.permission")
local semantics=require("lua.standard.authoring.vocabulary.requirements")
local M={}

-- Named checks and the original tuple notation share one representation throughout compilation.
local fields={concept=true,parameter=true,relation=true,origin=true,permission=true,reason=true,
    bound=true,args=true,afterInputs=true}

local function normalize(check,i)
    assert(type(check)=="table","expected requirement at "..i)
    local named=check.name~=nil or check.test~=nil
    if named then
        assert(check[1]==nil and check[2]==nil,"choose named or positional requirement at "..i)
    end
    local tuple=named and {} or check
    for field,value in pairs(check) do
        local key=field=="name" and 1 or field=="test" and 2 or field
        if type(key)=="number" then
            assert(key==1 or key==2,"unexpected requirement position "..key)
        else
            assert(fields[key],"unknown requirement field "..tostring(key).." at "..i)
        end
        if named then tuple[key]=value end
    end
    assert(type(tuple[1])=="string" and tuple[1]~="","missing requirement name at "..i)
    assert(tuple.origin==nil or tuple.relation,"origin requires a relation at "..i)
    assert(tuple.args==nil or tuple.bound,"arguments require a bound requirement at "..i)
    return tuple
end

function M.checks(checks)
    local out={}
    for i,check in ipairs(sequence(checks,"requirements")) do
        out[i]=normalize(check,i)
    end
    return out
end

function M.condition(test,key)
    if test.concept or test.relation then
        local parameter=assert(test.parameter,"missing parameter for "..key)
        local subject=a.arg(parameter)
        if test.concept then return a.invoke(test.concept,subject) end
        return a.invoke(test.relation,assert(test.origin,"missing origin for "..key),subject)
    end
    return test[2]
end

local function requirement(name,test,key,params,definitions,owner)
    local sources=0
    for _,key in ipairs({2,"permission","concept","relation","bound"}) do
        if test[key]~=nil then sources=sources+1 end
    end
    assert(sources==1,"expected one requirement for "..key)
    if test.bound then
        local bound=test.bound
        assert((bound.predicate~=nil)~=(bound.permission~=nil),"expected one bound requirement for "..key)
        return bound
    end
    if test.permission then return {permission=test.permission} end
    local check=M.condition(test,key)
    local query=D.query(key,params,"bool",check)
    query.declaration=owner
    query.source={action=name,requirement=test[1],parameter=test.parameter,
        concept=test.concept and Symbols.name(test.concept,"Concept"),
        relation=test.relation and Symbols.name(test.relation,"Relation")}
    definitions[#definitions+1]=query
    return {predicate=D.invoker(query)}
end

local function evaluate(step,key,args,settle)
    if step.permission then return permissions.reserve(step.permission,key,args,settle) end
    return step.predicate(unpackValues(args)),a.var(key)
end

local function evaluation(condition,reason,parameter)
    return a.assign("allowed",a.test(condition,reason,parameter))
end

function M.entry(condition,reason,parameter)
    return a.when(a.var("allowed"),{evaluation(condition,reason,parameter)})
end

-- Reuse the already compiled predicates with the caller's arguments. A
-- permission still selects against the enclosing proposal's reservations.
function M.include(checks,source,prefix,parameter,...)
    local args=require("lua.authoring.arguments").pack("included arguments",...)
    for _,step in ipairs(sequence(source,"included requirements")) do
        local target,description=semantics.bind(step,args)
        local bound={predicate=step.predicate,permission=step.permission,description=description}
        if not step.parameter then target=parameter end
        checks[#checks+1]={prefix.."."..step.label,bound=bound,args=args,parameter=target,reason=step.reason}
    end
end

function M.compile(name,params,args,checks,definitions,spec)
    local start=a.let("reservations",a.empty())
    local steps={start,a.let("allowed",true)}
    local admission=#steps+1
    local commit,settle,requirements={start},{},{}
    for _,test in ipairs(sequence(checks,"requirements")) do
        local key=name..".check."..assert(test[1])
        local step=requirement(name,test,key,params,definitions,spec.owner)
        step.label,step.params=test[1],params
        step.reason,step.parameter=test.reason,test.parameter
        step.description=semantics.requirement(test)
        requirements[#requirements+1]=step
        local query,passed,reserve=evaluate(step,key,test.bound and test.args or args,settle)
        local capture=a.let(key,query)
        local inspect={capture,evaluation(passed,test.reason or key,test.parameter)}
        if reserve then inspect[#inspect+1]=a.when(a.var("allowed"),{reserve}) end
        steps[#steps+1]=a.when(a.var("allowed"),inspect)
        commit[#commit+1]=capture
        local guard=spec.settle and a.require_available or a.guard
        commit[#commit+1]=guard(passed,test.reason or key,test.parameter)
        if reserve then commit[#commit+1]=reserve end
    end
    steps[#steps+1]=a.finish(a.var("allowed"))
    local query={kind="query",name=name..".allowed",params=params,result="bool",body=steps,decisionFor=name,admission=admission}
    query.declaration=spec.owner
    query=D.expose(query,spec.public)
    definitions[#definitions+1]=query
    return commit,settle,query,requirements
end

return M
