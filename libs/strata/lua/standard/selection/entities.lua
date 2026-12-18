-- Build live choices and exact permutations on the same validated answer
-- loop. Only an explicit ordering promises that the offered sequence is fixed.
local sequence=require("lua.sequence")
local a=require("lua.author")
local C=require("lua.standard.collections")
local verify=require("lua.standard.selection.verify")
local sample=require("lua.standard.selection.sample")
-- Keep any accepted prefix private. Only a complete, still eligible selection
-- can publish a receipt or reach the consuming effect.
local chooser,pool=a.var("select.chooser"),a.var("select.pool")
local M={}
local original=a.var("select.original")
local count,chosen=a.var("select.count"),a.var("select.chosen")

local function unchanged(items)
    return a.require_available(a.both(a.eq(items,original),C.allLive(original)),"ordering changed")
end

local function pick(steps,record,candidates,key)
    local offer=a.offer(record.prompt,a.var(key..".chooser"),a.var(key..".pool"))
    local id=a.var(key..".pick")
    steps[#steps+1]=a.let(key..".pick",record.forced and a.forced(offer) or offer)
    steps[#steps+1]=a.let(key..".valid",false)
    if record.retiredReason then
        steps[#steps+1]=a.require_available(a.exists(id),record.retiredReason)
    end
    for _,step in ipairs(verify(key,candidates)) do steps[#steps+1]=step end
    if record.mode=="order" then
        steps[#steps+1]=unchanged(pool)
    end
    steps[#steps+1]=a.require_available(a.var(key..".valid"),record.invalidReason or "selection invalidated")
    return a.recover(id)
end

local function single(steps,key,record,candidates)
    local subject,items=a.var(key..".chooser"),a.var(key..".pool")
    steps[#steps+1]=a.require_pool(subject,1,a.count(items),record.emptyReason or "no candidates")
    return pick(steps,record,candidates,key)
end

-- Inline a required input so the surrounding proposal owns both diagnostic
-- attribution and the intervention boundary following successful validation.
function M.requireOne(key,spec)
    local candidates=a.unique(C.items(assert(spec.items)))
    local steps={a.let(key..".chooser",assert(spec.chooser)),a.let(key..".pool",candidates)}
    local record={prompt=spec.prompt or key,forced=spec.forced,emptyReason=spec.emptyReason,
        retiredReason=spec.retiredReason,invalidReason=spec.invalidReason}
    local item=single(steps,key,record,candidates)
    steps[#steps+1]=a.let(key,item)
    return steps
end

local function group_pick(record,candidates,count,chosen)
    -- After every reply verify() restores the current pool. Exclude the
    -- validated prefix without walking every candidate in interpreted code.
    local take={
        a.each(chosen,"select.previous",{
            a.assign("select.pool",a.erase(pool,a.var("select.previous"))),
        }),
        a.require_pool(chooser,a.sub(count,a.count(chosen)),a.count(pool),"insufficient candidates"),
    }
    local item=pick(take,record,candidates,"select")
    take[#take+1]=a.assign("select.chosen",a.append(chosen,item))
    local complete=a.both(C.allLive(chosen),C.subset(chosen,pool))
    take[#take+1]=a.require_available(complete,"selection invalidated")
    return take
end

local function bounds(steps,record,spec,candidates)
    local low,high=a.var("select.min"),a.var("select.max")
    record.count=record.prompt..".count"
    steps[#steps+1]=a.let("select.min",(assert(spec.minimum,"missing minimum")))
    steps[#steps+1]=a.let("select.max",(assert(spec.maximum,"missing maximum")))
    steps[#steps+1]=a.require_available(a.both(a.lt(-1,low),a.negate(a.lt(high,low))),"invalid selection bounds")
    steps[#steps+1]=a.require_pool(chooser,low,a.count(pool),"insufficient candidates")
    steps[#steps+1]=a.assign("select.max",a.min(high,a.count(pool)))
    steps[#steps+1]=a.let("select.count",low)
    steps[#steps+1]=a.when(a.lt(low,high),{
        a.assign("select.count",a.prompt(record.count,chooser,low,high)),
        a.when(a.lt(0,count),{a.assign("select.pool",candidates)}),
    })
end

local function ordering(steps,record,spec,candidates)
    if record.forced==nil then record.forced=true end
    steps[#steps+1]=a.require_available(a.eq(pool,a.unique(pool)),"duplicate member")
    steps[#steps+1]=a.require_available(C.allLive(pool),"retired candidate")
    steps[#steps+1]=a.let("select.original",pool)
    steps[#steps+1]=a.let("select.count",a.count(pool))
    if spec.count~=nil then
        steps[#steps+1]=a.require_available(a.eq(count,spec.count),"unexpected ordering size")
    end
    if spec.reveal then
        for _,step in ipairs(sequence(spec.reveal(original,chooser),"program steps")) do steps[#steps+1]=step end
        steps[#steps+1]=unchanged(candidates)
    end
end

local function selection(record,spec,candidates)
    local steps={a.let("select.chooser",assert(spec.chooser)),a.let("select.pool",candidates)}
    if record.mode=="order" then
        ordering(steps,record,spec,candidates)
    elseif spec.count~=nil then
        steps[#steps+1]=a.let("select.count",spec.count)
        steps[#steps+1]=a.require_available(a.lt(-1,count),"invalid selection bounds")
        steps[#steps+1]=a.require_pool(chooser,count,a.count(pool),"insufficient candidates")
    elseif spec.minimum~=nil or spec.maximum~=nil then
        bounds(steps,record,spec,candidates)
    else
        record.emptyReason=spec.emptyReason
        local item=single(steps,"select",record,candidates)
        return steps,item,"ref"
    end
    steps[#steps+1]=a.let("select.chosen",a.empty())
    steps[#steps+1]=a.times(count,group_pick(record,candidates,count,chosen))
    return steps,chosen,"list",pool
end

function M.resolve(record,spec,candidates)
    local mode=record.mode
    assert(mode=="choose" or mode=="order" or mode=="sample","unknown selection mode")
    assert(not spec.reveal or mode=="order","only ordering freezes a reveal")
    if spec.maximum~=nil or spec.minimum~=nil then
        assert(mode=="choose" and spec.count==nil,"choose a range or an exact count")
    end
    record.order=spec.order or "selection"
    assert(record.order=="selection" or record.order=="source","unknown selection order")
    local items=C.items(assert(spec.items,"missing candidates"),"members")
    if mode~="order" then items=a.unique(items) end
    local resolve=mode=="sample" and sample or selection
    local steps,result,kind,source=resolve(record,spec,candidates)
    if record.order=="source" then
        assert(kind=="list" and mode~="order","source order requires a group selection")
        local sorted=a.filter(source,"select.member",a.contains(result,a.var("select.member")))
        steps[#steps+1]=a.assign("select.chosen",sorted)
    end
    return steps,result,kind,"list",items
end

return M
