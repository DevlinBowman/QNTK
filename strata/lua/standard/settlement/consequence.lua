-- Choose a treatment for every affected subject before any treatment can
-- change a sibling's eligibility. Earlier entries have first claim.
local a=require("lua.author")
local sequence=require("lua.sequence")
local S=require("lua.symbol")
local C={}
local subject=a.var("consequence.subject")

function C.define(spec)
    assert(type(spec.when)=="function" or S.is(spec.when,"Query"),"missing consequence predicate")
    local seen={}
    for _,item in ipairs(sequence(spec.treatments,"treatments")) do
        assert(type(item.name)=="string" and item.name~="" and not seen[item.name],"missing or duplicate treatment")
        assert(type(item.where)=="function","missing treatment predicate")
        assert((item.apply~=nil)~=(item.group~=nil),"supply individual or group treatment")
        seen[item.name]=true
    end
    assert(#spec.treatments>0,"missing treatments")
    return spec
end

function C.selection(rule,subjects)
    local live=a.filter(a.unique(subjects),"consequence.subject",a.live(subject))
    local predicate=rule.when(subject)
    return a.filter(live,"consequence.subject",predicate),predicate,subject
end

function C.affected(rule,subjects)
    return (C.selection(rule,subjects))
end

local function treatment(item,pool)
    if item.group then return sequence(item.group(pool),"group treatment steps") end
    local apply=sequence(item.apply(subject),"treatment steps")
    return {a.each(pool,"consequence.subject",{a.when(a.live(subject),apply)})}
end

local function record(name,index,pool)
    local event=a.publish(name..".treated",a.anchor(),a.var("settlement.wave"),index,pool,a.var("settlement.last"))
    return a.when(a.lt(0,a.count(pool)),{a.assign("settlement.last",event)})
end

local function extend(target,steps)
    for _,step in ipairs(sequence(steps,"program steps")) do target[#target+1]=step end
end

-- Compute first-match buckets without changing the caller's subject order.
local function classify(rule,subjects)
    local remaining=a.var("consequence.rest")
    local steps={a.let("consequence.rest",subjects)}
    local pools={}
    for _,item in ipairs(rule.treatments) do
        local key="consequence.group."..item.name
        local pool=a.var(key)
        pools[item.name]=pool
        steps[#steps+1]=a.let(key,a.filter(remaining,"consequence.subject",item.where(subject)))
        steps[#steps+1]=a.assign("consequence.rest",a.distinct_options(pool,remaining))
    end
    steps[#steps+1]=a.guard(a.eq(0,a.count(remaining)),"missing consequence treatment")
    return steps,pools
end

local function ordinary(rule,pools)
    local actions,publication={},{}
    for _,item in ipairs(rule.treatments) do
        local pool=pools[item.name]
        actions[#actions+1]=a.when(a.lt(0,a.count(pool)),treatment(item,pool))
        if item.publish then
            publication[#publication+1]=a.each(pool,"consequence.subject",item.publish(subject))
        end
    end
    if #publication>0 then actions[#actions+1]=a.together(publication) end
    return actions
end

local function simultaneous(batch,subjects,pools)
    local steps={}
    local before=a.var("settlement.boundary")
    extend(steps,sequence(batch.apply(subjects,pools,before),"simultaneous treatment"))
    if batch.publish then
        local facts=sequence(batch.publish(subjects,pools,before),"simultaneous facts")
        steps[#steps+1]=a.together(facts)
    end
    if batch.cleanup then extend(steps,sequence(batch.cleanup(subjects,pools,before),"simultaneous cleanup")) end
    return steps
end

function C.wave(name,rule,subjects,batch)
    local steps,pools=classify(rule,subjects)
    local actions=ordinary(rule,pools)
    if batch then
        local first=a.eq(a.var("settlement.wave"),1)
        steps[#steps+1]=a.when(first,simultaneous(batch,subjects,pools))
        steps[#steps+1]=a.when(a.negate(first),actions)
    else
        extend(steps,actions)
    end
    for index,item in ipairs(rule.treatments) do steps[#steps+1]=record(name,index,pools[item.name]) end
    return steps
end
return require("lua.authoring.arguments").exports("S.Consequence.",C)
