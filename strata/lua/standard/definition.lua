-- Give game authors named constructors for native declarations without a second semantics registry.
local a = require("lua.author")
local arguments=require("lua.authoring.arguments")
local sequence=require("lua.sequence")
local Symbol=require("lua.symbol")
local D = {}
local support=require("lua.standard.definition_support")

D.parameters=require("lua.inputs").parameters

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

local annotate=support.annotate

-- A proposal admits its inputs before exposing a single intervention point.
-- Keep the split explicit even when the action contains no permission costs.
function D.proposal(name,params,checks,apply,result,value)
    local body={unpack(sequence(checks,"proposal checks"))}
    body[#body+1]={op="admitted"}
    for _,step in ipairs(sequence(apply,"action steps")) do body[#body+1]=step end
    local definition=D.procedure(name,params,body,result,value)
    definition.intervention=#checks+2
    return definition
end

D.admit,D.intercept=support.admit,support.intercept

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
    return require("lua.standard.context").declare(fact,fields)
end

function D.route(family,key,definition)
    return {family=family,key=key,definition=definition}
end

-- A capture can depend on a named rule supplied by an enclosing fragment.
-- Preserve registration order for all other rules, including other listeners.
local function placeRule(rules,rule)
    if rule.beforeRule then
        for index,other in ipairs(rules) do
            if other.name==rule.beforeRule then
                table.insert(rules,index,rule)
                return
            end
        end
    end
    rules[#rules+1]=rule
end

-- A self-contained declaration supplies its own program or library. Keep
-- builders that need match-specific arguments explicit at their call sites.
local function fragment(piece)
    if not Symbol.is(piece) then return piece end
    assert(piece.build,"expected executable declaration "..piece.id)
    local built=piece:build()
    assert(type(built)=="table" and not Symbol.is(built),"expected rulebook fragment from "..piece.id)
    if built.name and (built.body or built.kind=="fact") and built.kind then
        return {definitions={built}}
    end
    assert(built.definitions or built.rules or built.fields or built.routes or built.records or built.expose,
        "expected rulebook fragment from "..piece.id)
    return built
end

function D.compose(setup, ...)
    local shared={}
    setup=fragment(setup)
    local output = {entities=setup.entities,seed=setup.seed,fields={},expose={},definitions={},rules={},routes={},records={}}
    for _, entry in ipairs(arguments.pack("rulebook fragments",setup,...)) do
        local piece=fragment(entry)
        if piece.history then
            assert(not output.history,"duplicate history policy")
            output.history=piece.history
        end
        for _,def in ipairs(sequence(piece.definitions or {},"definitions")) do
            support.append(output.definitions,shared,def)
        end
        for _, family in ipairs({"fields","routes"}) do
            for _, item in ipairs(sequence(piece[family] or {},family)) do table.insert(output[family], item) end
        end
        for _,rule in ipairs(sequence(piece.rules or {},"rules")) do placeRule(output.rules,rule) end
        for collection,rows in pairs(piece.records or {}) do
            local target=output.records[collection] or {}
            output.records[collection]=target
            for key,row in pairs(rows) do
                support.record(target,collection,key,row)
            end
        end
        for name, visibility in pairs(piece.expose or {}) do
            assert(not output.expose[name], "duplicate projection "..name)
            output.expose[name] = visibility
        end
    end
    if output.records.SymbolCatalog then
        return require("lua.standard.symbols.records").composed(output)
    end
    support.resolve(output)
    return output
end

function D.rule(phase, name, on, body)
    local observes=Symbol.is(on) and on or nil
    return {phase=phase,name=name,on=Symbol.name(on),observes=observes,body=body}
end

return arguments.exports("D.",D)
