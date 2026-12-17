-- Resolve the agreed work inside one response frame. An edit or a new
-- response interrupts a drain and requires the current roster to pass again.
local a=require("lua.author")
local D=require("lua.standard.definition")
local sequence=require("lua.sequence")
local item,removed=a.var("selectedWork"),a.var("removed")
local busy=a.lt(0,a.queued())

local function append(body,steps)
    for _,step in ipairs(sequence(steps or {},"resolution steps")) do body[#body+1]=step end
    return body
end

local function reopened(p)
    return a.either(a.lt(0,a.event_count(p.respond,a.anchor())),a.lt(0,a.event_count(p.refresh,a.anchor())))
end

local function continuation(p)
    local unchanged=a.eq(a.work_transition(item),a.queue_revision())
    if p.windows then unchanged=a.both(unchanged,a.eq(p.windows.frame,a.var("startingFrame"))) end
    local remaining=p.windows and p.windows.hasWork or busy
    return {
        a.assign("continue",false),
        a.when(a.both(p.active,a.both(remaining,unchanged)),{
            a.when(a.negate(reopened(p)),{a.assign("continue",a.eq(p.roster,a.var("agreement")))}),
        }),
    }
end

-- A handoff during resolution can change who will execute the next item
-- without changing who was entitled to respond when that item was exposed.
local function assign_pending(p,spec,select)
    local nextItem,controller=a.var("nextItem"),a.var("referenceController")
    local steps={
        a.let("nextItem",a.invoke(p.nextWork)),
        a.when(a.eq(nextItem,a.opening()),{a.assign("nextItem",a.work_at(1))}),
        a.let("referenceController",a.owner_at(nextItem)),
    }
    if p.controllerAt=="removal" then
        local prior=a.var("previousController")
        steps[#steps+1]=a.when(a.earlier(nextItem,a.queue_removal()),{
            a.let("previousController",a.work_controller(nextItem,a.queue_removal())),
            a.when(a.exists(prior),{a.assign("referenceController",a.recover(prior))}),
        })
    end
    steps[#steps+1]=a.set(p.scope,p.holder,select(p,spec.afterResolution,controller))
    return steps
end

-- An inner cancellation or withdrawal can be the operation that empties
-- the queue. Under removal policy use that item's controller at that time.
local function assign_empty(p,spec,select)
    local steps={}
    if p.controllerAt=="removal" then
        local final=a.removed_work(a.queue_removal())
        local previous=a.var("finalController")
        steps[#steps+1]=a.let("finalController",a.work_controller(final,a.queue_removal()))
        steps[#steps+1]=a.when(a.exists(previous),{a.assign("removed",a.recover(previous))})
    end
    local nextSeat=select(p,spec.afterDrain or spec.afterResolution,removed)
    steps[#steps+1]=a.set(p.scope,p.holder,nextSeat)
    return steps
end

local function authority(p,spec,select)
    return a.when(p.active,{
        a.when(a.both(busy,a.negate(reopened(p))),assign_pending(p,spec,select)),
        -- An exclusive child can hand off priority and finish before its
        -- parent returns. Preserve that authority through the empty window.
        a.when(a.negate(busy),append({
            a.when(a.negate(reopened(p)),assign_empty(p,spec,select)),
        },spec.drained)),
    })
end

-- In an ordered queue the adjacent item is known before dispatch. Publish
-- the holder now so a suspended effect sees the correct seat. A later edit
-- or response still takes precedence at settlement.
local function publish(p,spec,select)
    local pending,depth={},2
    if spec.resolution.order=="oldest" then
        local size=p.windows and a.queued_since(p.windows.frame) or a.queued()
        -- A sole item in this frame exposes the parent's top, at depth two.
        depth=a.var("exposedDepth")
        pending={a.let("exposedDepth",2),a.when(a.lt(1,size),{
            a.assign("exposedDepth",a.sub(size,1)),
        })}
    end
    local nextSeat=select(p,spec.afterResolution,a.owner_at(a.work_at(depth)))
    pending[#pending+1]=a.set(p.scope,p.holder,nextSeat)
    local lastSeat=select(p,spec.afterDrain or spec.afterResolution,removed)
    return {
        a.when(a.lt(1,a.queued()),pending),
        a.when(a.eq(1,a.queued()),{a.set(p.scope,p.holder,lastSeat)}),
    }
end

return function(p,spec,plan,mode,select)
    local step={
        a.let("selectedWork",a.invoke(p.nextWork)),
        a.guard(a.has_work(item),"empty response window"),
        a.assign("removed",a.owner_at(item)),
    }
    if p.publishOnRemoval then append(step,publish(p,spec,select)) end
    append(step,plan.apply(item))
    append(step,spec.settle)
    local steps={a.let("removed",a.actor())}
    if mode=="all" then
        steps[#steps+1]=a.let("startingFrame",p.windows and p.windows.frame or a.opening())
        steps[#steps+1]=a.let("agreement",p.roster)
        steps[#steps+1]=a.let("continue",false)
        append(step,continuation(p))
        steps[#steps+1]=a.stabilize(spec.resolution.limit or 65536,step,a.var("continue"))
    else
        append(steps,step)
    end
    steps[#steps+1]=authority(p,spec,select)
    return D.procedure(p.resolve,"",steps)
end
