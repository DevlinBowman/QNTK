-- Give game authors named constructors for native declarations without a second semantics registry.
local a = require("lua.author")
local arguments=require("lua.authoring.arguments")
local sequence=require("lua.sequence")
local Symbol=require("lua.symbol")
local D = {}
local transformations=require("lua.standard.composition.transformations")

local inputs=require("lua.inputs")
local unpackValues=table.unpack or rawget(_G,"unpack")
D.parameters=inputs.parameters

-- Splice complete lists into a body without adding a runtime boundary.
-- Keep the original instructions, including all checked application links.
function D.steps(...)
    local body={}
    local function append(step)
        assert(type(step)=="table" and type(step.op)=="string","expected a program step")
        for key in pairs(step) do
            assert(type(key)~="number","unexpected list entry on a program step")
        end
        body[#body+1]=step
    end
    for _,part in ipairs(arguments.pack("step groups",...)) do
        if type(part)=="table" and part.op then append(part)
        else
            for _,step in ipairs(sequence(part,"program steps")) do append(step) end
        end
    end
    return body
end

-- A fact's own signature determines the operand order for either form.
local function publication(write,fact,fields)
    assert(fact.kind=="fact" and type(fields)=="table","expected a fact and named inputs")
    local owner=Symbol.primary(fact,"Fact")
    assert(not fact.declaration or owner,"mismatched fact declaration "..fact.name)
    local values=inputs.pack(D.parameters(fact.params),fields,fact.name.." input")
    return write(owner or fact.name,unpackValues(values))
end

function D.emit(fact,fields) return publication(a.emit,fact,fields) end
function D.publish(fact,fields) return publication(a.publish,fact,fields) end

local function callable(kind, name, params, body, result, value)
    local steps = {}
    for _, step in ipairs(sequence(body,"program steps")) do steps[#steps+1] = step end
    if value == nil then steps[#steps+1] = a.finish()
    else steps[#steps+1] = a.finish(value) end
    local def={kind=kind,name=name,params=params,result=result,body=steps}
    if Symbol.is(name) then
        local expected=kind=="query" and "Query" or "Action"
        if kind=="procedure" and Symbol.is(name,"Operation") then expected="Operation" end
        def.name,def.declaration=Symbol.name(name,expected),name
    end
    return def
end

for _, kind in ipairs({"procedure","command","interrupt","ability"}) do
    D[kind] = function(name, params, body, result, value)
        return callable(kind, name, params, body, result, value)
    end
end

-- A helper can belong to an Action while carrying its own native name.
-- Keep that distinction when a caller imports its decision or predicate.
function D.invoker(definition)
    local function invoke(...)
        local call=a.invoke(Symbol.primary(definition) or definition.name,...)
        if type(call.name)=="string" then call.programOwner=definition.declaration end
        return call
    end
    return arguments.invoker(definition.name,invoke,D.parameters(definition.params))
end

local annotate=transformations.annotate

-- A proposal admits its inputs before exposing a single intervention point.
-- Keep the split explicit even when the action contains no permission costs.
function D.proposal(name,params,checks,apply,result,value)
    local body={unpackValues(sequence(checks,"proposal checks"))}
    body[#body+1]={op="admitted"}
    for _,step in ipairs(sequence(apply,"action steps")) do body[#body+1]=step end
    local definition=D.procedure(name,params,body,result,value)
    definition.intervention=#checks+2
    return definition
end

D.admit,D.intercept=transformations.admit,transformations.intercept

function D.scope(definition,role)
    assert(not definition.scope and (role=="action" or role=="chain"),"invalid scope")
    return annotate(definition,"scope",role)
end

-- Omission leaves a fragment open to publication by its owner. An explicit
-- refusal remains private. Defer requested exports until admission is bound.
function D.expose(definition,public)
    assert(definition.kind=="query" or definition.kind=="procedure","export a procedure or query")
    assert(public==nil or type(public)=="boolean","expected boolean public on "..definition.name)
    local owner=Symbol.actionOf(definition)
    if definition.exported==false or (owner and owner.public==false) then public=false end
    if public==nil then return definition end
    local waiting=public and owner and owner.present and not definition.boundPolicy
    local copy=annotate(definition,"exported",public)
    if waiting then copy.exported=nil end
    copy.pendingExport=waiting or nil
    return copy
end

function D.export(definition)
    local result=D.expose(definition,true)
    assert(result.exported~=false,"private operation "..definition.name)
    return result
end

function D.asAction(definition,public)
    assert(definition.kind=="procedure","expected an Action procedure")
    local owner=Symbol.actionOf(definition)
    if public==nil and owner then public=owner.public end
    local action=definition.scope and definition or D.scope(definition,"action")
    return D.expose(action,public)
end

function D.query(name, params, result, value)
    return callable("query", name, params, {}, result, value)
end

-- Keep unsafe or expensive reads out of the rejected branch of a projection.
function D.guarded_query(name,params,result,condition,value,fallback)
    return callable("query",name,params,{
        a.let("answer",fallback),a.when(condition,{a.assign("answer",value)}),
    },result,a.var("answer"))
end

function D.fact(name, params)
    local declaration=Symbol.is(name) and name or nil
    return {kind="fact",name=Symbol.name(name),params=params,declaration=declaration}
end

function D.context(fact,fields)
    return require("lua.standard.authoring.vocabulary.fact_context").declare(fact,fields)
end

function D.route(family,key,definition)
    return {family=family,key=key,definition=definition}
end

D.compose=require("lua.standard.composition.fragments")

function D.rule(phase, name, on, body)
    local observes=Symbol.is(on) and on or nil
    return {phase=phase,name=name,on=Symbol.name(on),observes=observes,body=body}
end

return arguments.exports("D.",D)
