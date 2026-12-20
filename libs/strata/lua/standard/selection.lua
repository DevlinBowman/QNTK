-- Reuse the declared noun and role queries for targeting. Recovery receives no live reference
-- until the captured identity is both present and eligible in the current game.
local sequence=require("lua.sequence")
local unpackValues = table.unpack or rawget(_G, "unpack")
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("lua.standard.collections")
local work=require("lua.standard.selection.work")
local calls=require("lua.standard.selection.calls")
local M={from=calls.from,compile=calls.compile,Retarget=require("lua.standard.selection.retarget")}

local prompts=require("lua.standard.selection.prompts")
M.pick,M.may,M.options=prompts.pick,prompts.may,prompts.options
local filters=require("lua.standard.selection.filter")
M.filter=filters.define
M.world = require("lua.standard.selection.world").filter

function M.candidates(selector,origin,source,item)
    if selector.work then
        assert(source==nil and item==nil,"use named work filters")
        return calls.workItems(selector,origin)
    end
    return filters.candidates(selector,origin,source,item)
end

-- A confirmation supplies one affirmative value or explicitly declines.
-- Only this convenience maps the two response kinds onto a boolean.
function M.confirm(name,chooser,key,available)
    local steps = {a.let(key, false)}
    ---@type StrataValue
    local limit = 1

    if available~=nil then
        limit=a.var(key..".limit")
        steps[#steps+1]=a.let(key..".limit",0)
        steps[#steps+1]=a.when(available,{a.assign(key..".limit",1)})
    end
    local confirm=a.prompt(name,chooser,1,limit)
    steps[#steps+1]=a.may(key..".answer",confirm,{a.assign(key,true)})
    return steps
end

function M.selector(name,spec)
    local candidate=a.var("candidate")
    local pool=assert(spec.items)
    local matches=a.invoke(assert(spec.concept),candidate)
    if spec.relation then
        matches=a.both(matches,a.invoke(spec.relation,assert(spec.origin),candidate))
    end
    return D.export(D.query(name,spec.params or "","list",a.filter(pool,"candidate",matches)))
end

-- A proposed target saves a private question only when the current pool
-- still contains it. Invalid intent falls through to the normal offer.
local function select_one(name,spec,pool,chooser)
    local prompt=a.offer(name,chooser,pool,spec.work)
    if not spec.intent then return {a.let(name..".pick",prompt)} end
    local index=assert(spec.index)
    local supplied=a.nth(spec.intent,index)
    local eligible=a.lt(index-1,a.count(spec.intent))
    if spec.intentBy then eligible=a.both(a.eq(spec.intentBy,a.id(chooser)),eligible) end
    return {
        a.let(name..".pick",a.id(a.nth(pool,1))),
        a.let(name..".supplied",false),
        a.when(eligible,{
            a.when(a.contains(pool,supplied),{
                a.assign(name..".pick",a.id(supplied)),a.assign(name..".supplied",true),
            }),
        }),
        a.when(a.negate(a.var(name..".supplied")),{a.assign(name..".pick",prompt)}),
    }
end

local verify=require("lua.standard.selection.verify")

function M.choose(name,spec)
    local pool,valid=a.var(name..".pool"),a.var(name..".valid")
    local chooser=a.var(name..".chooser")
    local recovery={a.report_choice(chooser,1,a.count(pool),spec.policy or "fallback")}
    for _,step in ipairs(sequence(assert(spec.unavailable,"declare an unavailable outcome"),"program steps")) do
        recovery[#recovery+1]=step
    end
    local select=select_one(name,spec,pool,chooser)
    local checks=verify(name,a.unique(C.items(spec.recheck or spec.items)),spec.apply)
    if spec.current then
        select[#select+1]=a.when(spec.current,checks)
    else
        for _,step in ipairs(checks) do select[#select+1]=step end
    end
    return {
        a.let(name..".chooser",assert(spec.chooser)),
        a.let(name..".pool",a.unique(C.items(assert(spec.items)))),
        a.let(name..".valid",false),
        a.when(a.lt(0,a.count(pool)),select),
        a.when(a.negate(valid),recovery),
    }
end
local entities=require("lua.standard.selection.entities")

M.requireOne=entities.requireOne

local function publish(record,spec,steps,chosen,result)
    local cause=a.work_of(a.anchor())
    record.result=result
    if record.mode=="all" then
        return work.publishAll(record,spec,steps,chosen,cause)
    end
    local fields="work:event selected:"..result
    local emit=a.emit(record.receipt,cause,chosen)
    if record.mode~="sample" then
        fields="work:event offeredTo:ref selected:"..result
        emit=a.emit(record.receipt,cause,a.var("select.chooser"),chosen)
    end
    steps[#steps+1]=emit
    if spec.onSelected then
        for _,step in ipairs(sequence(spec.onSelected(cause,chosen),"program steps")) do steps[#steps+1]=step end
    end
    return fields
end

function M.define(reference,spec)
    local name=require("lua.symbol").name(reference,"Action")
    local params=spec.params or ""
    local query,receipt=name..".candidates",name..".selected"
    local args={}
    for i,key in ipairs(D.parameters(params)) do args[i]=a.arg(key) end
    local candidates = a.invoke(query, unpackValues(args))
    local record={candidates=query,receipt=receipt,latest=name..".latest",mode=spec.mode or "choose"}
    assert(spec.forced==nil or type(spec.forced)=="boolean","invalid forced input policy")
    if record.mode~="sample" and record.mode~="all" then record.prompt,record.forced=spec.prompt or name,spec.forced end
    local steps,chosen,result,collection,items
    if spec.kind=="work" then
        assert((not spec.mode or spec.mode=="all") and not spec.count and not spec.reveal,"invalid work selection")
        record.mode=spec.mode or "work"
        steps,chosen,result,collection,items=work.resolve(record,spec,candidates)
    else
        assert(not spec.kind and not spec.matches,"expected entity items or a work selector")
        steps,chosen,result,collection,items=entities.resolve(record,spec,candidates)
    end
    if record.mode=="all" then record.cardinality="all"
    elseif result~="list" then record.cardinality="one"
    elseif record.mode=="order" then record.cardinality="all"
    elseif spec.count~=nil then record.cardinality="exact"
    else record.cardinality="range" end
    local fields=publish(record,spec,steps,chosen,result)
    local body={}
    for _,step in ipairs(sequence(spec.requires or {},"requirements")) do body[#body+1]=step end
    for _,step in ipairs(steps) do body[#body+1]=step end
    local procedure=D.procedure(reference,params,body,result,chosen)
    local poolQuery=D.query(query,params,collection,items)
    poolQuery.declaration=procedure.declaration
    return {records={Selection={[name]=record}},selected=receipt,
        select=function(...) return a.invoke(reference,...) end,
        candidates=function(...) return a.invoke(query,...) end,
        definitions={
            poolQuery,
            D.fact(receipt,fields),
            D.query(record.latest,"work:event","event",a.history_by(receipt,"work",a.arg("work"))),
            D.expose(procedure,spec.public),
            record.member and D.fact(record.member,"selection:event selected:event") or nil,
        },
    }
end

local questions = require("lua.standard.selection.questions")
M.any = questions.any
M.none = questions.none
M.all = questions.all
M.count = questions.count
M.did = questions.did
M.without = questions.without

return require("lua.authoring.arguments").exports("S.Selection.",M)
