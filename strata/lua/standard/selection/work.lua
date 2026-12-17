-- An offer freezes occurrence identities. Recheck the exact answer against
-- current authority and pending status before giving it to the caller.
local sequence=require("lua.sequence")
local a=require("lua.author")
local M={}

function M.pick(key,spec)
    local item=a.var(key..".event")
    local offer=a.offer_event(spec.prompt,spec.chooser,spec.pool,spec.work)
    local steps={a.let(key..".event",spec.forced and a.forced(offer) or offer)}
    local accept=spec.apply(item)
    if spec.matches then accept={a.when(spec.matches(item),accept)} end
    accept={a.when(spec.current(item),accept)}
    for _,step in ipairs(accept) do steps[#steps+1]=step end
    return steps,item
end

-- Queries, offers and whole-set selection share order and eligibility.
-- Reading the pool alone never produces a selection receipt.
function M.items(spec)
    local items=a.work_items(spec.order or "newest")
    if spec.matches then items=a.filter(items,"candidate",spec.matches(a.var("candidate"))) end
    return items
end

-- Bind a complete set to this work without asking a player. The header
-- distinguishes an empty selection from an operation that never happened.
function M.publishAll(record,spec,steps,chosen,cause)
    record.member=record.receipt..".member"
    steps[#steps+1]=a.let("select.header",a.publish(record.receipt,cause,a.count(chosen)))
    local item=a.var("select.item")
    local body={a.emit(record.member,a.var("select.header"),item)}
    if spec.onSelected then
        for _,step in ipairs(sequence(spec.onSelected(cause,item),"program steps")) do body[#body+1]=step end
    end
    steps[#steps+1]=a.each(chosen,"select.item",body)
    return "work:event count:int"
end

function M.resolve(record,spec,candidates)
    assert(not spec.items and not spec.minimum and not spec.maximum,"select one pending occurrence")
    local chooser,pool=a.var("select.chooser"),a.var("select.pool")
    if record.mode=="all" then
        record.order=spec.order or "newest"
        return {a.let("select.pool",candidates)},pool,"event_list","event_list",M.items(spec)
    end
    local steps={
        a.let("select.chooser",assert(spec.chooser)),
        a.let("select.pool",candidates),
        a.require_pool(chooser,1,a.count(pool),"no pending candidates"),
        a.let("select.valid",false),
    }
    local ask,item=M.pick("select",{
        chooser=chooser,pool=pool,prompt=record.prompt,current=a.has_work,matches=spec.matches,forced=record.forced,
        apply=function() return {a.assign("select.valid",true)} end,
    })
    for _,step in ipairs(ask) do steps[#steps+1]=step end
    steps[#steps+1]=a.require_available(a.var("select.valid"),"selection invalidated")
    record.order=spec.order or "newest"
    return steps,item,"event","event_list",M.items(spec)
end

return M
