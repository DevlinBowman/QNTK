-- Compile game concepts, relative roles and action checks into ordinary typed queries and procedures.
local sequence=require("lua.sequence")
local D=require("lua.standard.definition")
local a=require("lua.author")
local permissions=require("lua.standard.rulebook.permission")
local selection=require("lua.standard.selection")
local Symbols=require("lua.standard.symbols")
local decision=require("lua.standard.rulebook.decision")
local boundary=require("lua.authoring.arguments")
-- A policy can be applied before or after linking. Keep the records on
-- the returned book in step with any programs or rules the policy changed.
local function transform(name,change)
    local function apply(book,...)
        require("lua.symbol.assembly").beforeTransform(book)
        return require("lua.standard.symbols.records").reindex(change(book,...))
    end
    return boundary.forward("R."..name,apply,change)
end
local R={publish=transform("publish",require("lua.standard.rulebook.publish")),resolution=require("lua.standard.resolution.decision"),
    permission=permissions.declare,extend=transform("extend",permissions.extend),explain=permissions.explain,
    selector=selection.selector,choose=selection.choose,redirect=transform("redirect",require("lua.standard.rulebook.redirect"))}

local function arguments(params)
    local args={}
    for _,key in ipairs(D.parameters(params)) do args[#args+1]=a.arg(key) end
    return args
end

local function predicate(name,params,domain,value)
    if not domain then return D.export(D.query(name,params,"bool",value)) end
    return D.export({kind="query",name=name,params=params,result="bool",body={
        a.let("matches",false),
        a.when(domain,{a.assign("matches",value)}),
        a.finish(a.var("matches")),
    }})
end

function R.concept(name,spec)
    local owner=Symbols.is(name,"Concept") and name or nil
    if owner then
        assert(spec.extends==nil,"the symbol owns its parent")
        spec={extends=name.extends,where=spec.where}
        name=name.name
    end
    local subject=a.arg("subject")
    local parent=spec.extends and a.invoke(spec.extends,subject)
    local query=predicate(name,"subject:ref",parent,spec.where(subject))
    query.category="concept"
    query.declaration=owner
    query.extends=spec.extends and Symbols.name(spec.extends,"Concept")
    return query
end

function R.relation(name,spec)
    local owner=Symbols.is(name,"Relation") and name or nil
    if owner then
        assert(spec.from==nil and spec.to==nil,"the symbol owns its endpoints")
        assert(Symbols.is(name.from,"Concept") and Symbols.is(name.to,"Concept"),"expected concept endpoints")
        spec={from=name.from,to=name.to,where=spec.where}
        name=name.name
    end
    local origin,subject=a.arg("origin"),a.arg("subject")
    local domain=a.both(a.invoke(assert(spec.from),origin),a.invoke(assert(spec.to),subject))
    local query=predicate(name,"origin:ref subject:ref",domain,spec.where(origin,subject))
    query.category="relation"
    query.declaration=owner
    query.from,query.to=Symbols.name(spec.from,"Concept"),Symbols.name(spec.to,"Concept")
    return query
end

-- Compile a standalone decision when the caller owns the continuation.
-- Spending permissions requires an action with its own reservation scope.
function R.assessment(name,params,checks)
    checks=decision.checks(checks)
    for _,test in ipairs(checks) do
        assert(not (test.bound or test).permission,"permission requires an action")
    end
    local definitions={}
    local _,_,allowed=decision.compile(Symbols.name(name),params,arguments(params),checks,definitions,{
        public=false,owner=Symbols.is(name) and name or nil,
    })
    return {definitions=definitions,allowed=D.invoker(allowed)}
end

function R.action(name,spec)
    local definitions={}
    local params=spec.params or ""
    local args=arguments(params)
    local key=Symbols.name(name,"Action")
    local public=spec.public
    if public==nil and not spec.privateByDefault then public=true end
    local owner=Symbols.is(name) and name or spec.declaration
    if spec.declaration then
        assert(Symbols.is(spec.declaration) and owner==spec.declaration,"conflicting action declaration")
    end
    local declared=decision.checks(spec.requires)
    local checks,body,allowed,requirements=decision.compile(key,params,args,declared,definitions,{
        owner=owner,public=public,settle=spec.settle,
    })
    for _,step in ipairs(sequence(assert(spec.apply),"action steps")) do body[#body+1]=step end
    if spec.original then checks=D.steps(spec.original,checks) end
    local action=D.proposal(name,params,checks,body,spec.result,spec.value)
    action.declaration=owner
    action.requirements=require("lua.standard.authoring.vocabulary.requirements").requirements(requirements)
    action=D.asAction(action,public)
    definitions[#definitions+1]=action
    return {definitions=definitions,invoke=D.invoker(action),allowed=D.invoker(allowed),
        operation=action,decision=allowed,requirements=requirements}
end

return boundary.exports("R.",R)
