-- Validate resolution once and distinguish an unavailable effect from an
-- invalidated declaration. Both outcomes run the shared cleanup policy.
local a=require("lua.author")
local collections=require("lua.standard.collections")
local sequence=require("lua.sequence")
local D=require("lua.standard.definition")
local status={unavailable=0,ready=1,waiting=2,source=3,invalid=4}
local R={admission=status}

-- Only a direct effect completion satisfies this resolution. A reaction may
-- have executed the same program in the meantime under a different parent.
local function effect_result(spec)
    local steps,completed={},spec.completed
    if spec.effect then
        assert(completed==nil,"ambiguous completion check")
        steps,completed=require("lua.standard.program").completion(spec.effect)
    end
    assert(completed~=nil,"missing effect definition")
    local failed={a.disposition("failed")}
    for _,step in ipairs(sequence(spec.failed or {},"failed effect")) do failed[#failed+1]=step end
    steps[#steps+1]=a.when(a.negate(completed),failed)
    return steps
end

-- Both paths freeze the first failing gate. Incomplete inputs and retired
-- selections must never reach selectors which dereference a target.
local verdict=a.var("timing.admission")
local ready=a.eq(verdict,status.ready)
local function reject(test,code)
    return a.when(ready,{a.when(a.negate(test),{a.assign("timing.admission",code)})})
end

local function gates(spec)
    local body={}
    if spec.source~=nil then body[#body+1]=reject(spec.source,status.source) end
    if spec.complete~=nil then body[#body+1]=reject(spec.complete,status.waiting) end
    if spec.targets then body[#body+1]=reject(collections.allLive(spec.targets),status.invalid) end
    for _,test in ipairs(sequence(spec.requires or {},"resolution requirements")) do
        body[#body+1]=reject(test,status.invalid)
    end
    if spec.check or (spec.targets and not spec.planned) then
        local check=assert(spec.check,"missing target check")(a.var("timing.target"))
        body[#body+1]=a.when(ready,{
            a.each(assert(spec.targets,"missing targets"),"timing.target",{reject(check,status.invalid)}),
        })
    end
    return body
end

local function execute(spec,checks)
    local body={a.let("timing.admission",status.ready)}
    for _,step in ipairs(gates(checks)) do body[#body+1]=step end
    local run={}
    for _,steps in ipairs({spec.before or {},assert(spec.apply),spec.after or {}}) do
        for _,step in ipairs(sequence(steps,"resolution steps")) do run[#run+1]=step end
    end
    if spec.effect or spec.completed~=nil or spec.failed then
        for _,step in ipairs(effect_result(spec)) do run[#run+1]=step end
    end
    local invalid={a.disposition("invalidated")}
    for _,step in ipairs(sequence(spec.invalid or {},"invalid outcome")) do invalid[#invalid+1]=step end
    body[#body+1]=a.when(ready,run)
    body[#body+1]=a.when(a.negate(ready),invalid)
    for _,step in ipairs(sequence(spec.cleanup or {},"cleanup")) do body[#body+1]=step end
    return body
end

function R.resolve(spec)
    assert(not spec.admission,"use Timing.resolver for inspectable admission")
    return execute(spec,spec)
end

-- A target plan already knows its completeness and live predicates. A game
-- may still require a source or impose additional checks on each target.
local function admission(spec,read,controller)
    local extra={}
    if spec.admission then extra=assert(spec.admission(read,controller),"missing admission rules") end
    if not spec.plan then return extra end
    assert(extra.complete==nil and extra.targets==nil,"target plan owns completeness and targets")
    local targets=read("targets")
    local valid,complete=spec.plan:recheck(read,controller,targets)
    local requires={valid}
    for _,check in ipairs(sequence(extra.requires or {},"resolution requirements")) do
        requires[#requires+1]=check
    end
    return {source=extra.source,targets=targets,complete=complete,planned=true,requires=requires,check=extra.check}
end

function R.inspectAdmission(session,actor,query,work)
    local code=query and session:query(actor,query,{work})
    if code==status.ready then return {state="pending"} end
    if code==status.waiting then return {state="awaiting_input"} end
    if code==status.source then return {state="blocked",cause="source_missing"} end
    if code==status.invalid then return {state="blocked",cause="targets_invalid"} end
    return {state="unknown",cause="unknown"}
end

-- Read live work slots for inspection and the admitted arguments for
-- execution. A settled occurrence cannot be read through the pending API.
function R.resolver(name,params,spec)
    assert(spec.plan or spec.admission,"missing resolution admission")
    for _,key in ipairs({"source","complete","requires","targets","check"}) do
        assert(spec[key]==nil,"put "..key.." in admission")
    end
    local body=execute(spec,admission(spec,a.arg,a.controller()))
    local work=a.arg("work")
    local function read(key) return a.pending_at(work,name,key) end
    local pending=gates(admission(spec,read,a.owner_at(work)))
    table.insert(pending,1,a.assign("timing.admission",status.ready))
    local query={kind="query",name=name..".admission",params="work:event",result="int",body={
        a.let("timing.admission",status.unavailable),
        a.when(a.has_work(work),{a.when(a.matching_at(work,name),pending)}),
        a.finish(verdict),
    }}
    return D.procedure(name,params,body),query
end
return R
