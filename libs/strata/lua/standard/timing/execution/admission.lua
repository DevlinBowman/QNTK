-- Commit targets on the original work identity and resolve exclusive work
-- before returning. Game policy supplies candidate queries and outcome steps.
local a=require("lua.author")
local capture=require("lua.standard.timing.reactions.capture")
local evidence=require("lua.standard.timing.reactions.evidence")
local choose_event=require("lua.standard.timing.execution.event_slot")
local selection=require("lua.standard.selection")
local sequence=require("lua.sequence")
local viable,work,targets=a.var("timing.viable"),a.var("timing.work"),a.var("timing.targets")

local function append(out,steps)
    for _,step in ipairs(sequence(steps or {},"timing steps")) do out[#out+1]=step end
end

-- Selection may pause after payment or copy a declaration whose live
-- inputs have changed. Read the values on the work being admitted.
local function captured(spec)
    return function(key) return a.pending_at(work,spec.proc,key) end
end

local function choose(spec,slot,index)
    local controller=a.owner_at(work)
    local items=slot.items(targets,controller,captured(spec))
    local steps=selection.choose(slot.name,{
        chooser=slot.chooser or spec.chooser or controller,work=work,items=items,policy=spec.policy or "cancel",
        intent=spec.intent and a.var("timing.intent"),intentBy=a.var("timing.intentBy"),
        index=index,current=a.matching_at(work,spec.proc),
        apply=function(value)
            return {
                a.assign("timing.targets",a.append(targets,value)),
                a.retarget_at(work,spec.proc,spec.parameter or "targets",targets),
            }
        end,
        unavailable={a.assign("timing.viable",false)},
    })
    return a.when(viable,steps)
end

local function accepted(profile,spec)
    local steps,follow={},{}
    evidence.record(steps,profile,spec,work)
    if spec.plan then spec.plan:selections(work,spec.proc,steps) end
    local committed=spec.committed
    if type(committed)=="function" then committed=committed(work) end
    append(steps,committed)
    if profile.execution=="immediate" then
        follow[#follow+1]=a.resolve_at(work)
        append(follow,spec.resolved or profile.continuation)
    else
        append(follow,spec.queued or profile.continuation)
    end
    if #steps==0 then return follow end
    steps[#steps+1]=a.when(a.matching_at(work,spec.proc),follow)
    return steps
end

local function rejected(spec)
    local cancel={a.cancel_at(work)}
    local cancelled=spec.cancelled
    if type(cancelled)=="function" then cancelled=cancelled(work) end
    append(cancel,cancelled)
    local live=a.matching_at(work,spec.proc)
    if not spec.withdrawn then return {a.when(live,cancel)} end
    -- Freeze work presence before running either outcome. Cancellation by
    -- this admission must never count as an independent removal.
    return {
        a.let("timing.live",live),
        a.when(a.var("timing.live"),cancel),
        a.when(a.negate(a.var("timing.live")),spec.withdrawn(work)),
    }
end

-- Publication can itself trigger a rule that removes or rewrites the work.
-- Check the occurrence before inviting a chooser or publishing another stage.
local function represent(steps,spec)
    local live=a.matching_at(work,spec.proc)
    if spec.capture then
        assert(spec.activation and not spec.work,"capture requires a fresh activation")
        steps[#steps+1]=capture.represent(spec.capture,work)
        steps[#steps+1]=a.assign("timing.viable",live)
    end
    if not spec.represented then return end
    assert(not spec.work,"only fresh work can be represented")
    local publication={}
    append(publication,spec.represented(work))
    if spec.capture or spec.withdrawn then
        publication[#publication+1]=a.assign("timing.viable",live)
    else
        publication[#publication+1]=a.guard(live,"admission work changed")
    end
    if spec.capture then steps[#steps+1]=a.when(viable,publication)
    else append(steps,publication) end
end

-- Command routes already validated their event arguments. Earned work has
-- no caller-supplied intent and must ask for every input in declared order.
local function planned(spec)
    local plan=spec.plan
    assert(not spec.args and not spec.events and not spec.work,"planned admission needs fresh named inputs")
    local fresh=spec.slots==nil
    local args=plan:pack(spec.inputs,fresh)
    if not fresh then return args,spec.slots end
    return args,plan:conversation(plan:selectionContext(spec.controller,spec.inputs or plan.bindings),nil,true)
end

return function(profile,spec)
    local args,slots=spec.args,spec.slots
    if spec.plan then args,slots=planned(spec)
    else assert(not spec.inputs,"named work inputs require a plan") end
    local enqueue=spec.work
    if enqueue then
        assert(not spec.args and not spec.link,"existing work already has arguments and lifetime")
    else
        args=sequence(args or {},"work arguments")
        enqueue=a.enqueue(assert(spec.controller),assert(spec.proc),unpack(args))
    end
    local steps={a.let("timing.work",enqueue),a.let("timing.viable",true)}
    if spec.work then steps[#steps+1]=a.guard(a.matching_at(work,spec.proc),"unexpected pending operation") end
    slots=sequence(slots or {},"target slots")
    if spec.intent and #slots>0 then
        -- Freeze what was supplied before any slot can pause or its author can leave.
        steps[#steps+1]=a.let("timing.intentBy",a.id(spec.intentBy or a.owner_at(work)))
        steps[#steps+1]=a.let("timing.intent",spec.intent)
    end
    if spec.link then steps[#steps+1]=a.link(spec.link) end
    represent(steps,spec)
    for _,slot in ipairs(sequence(spec.events or {},"event slots")) do
        steps[#steps+1]=choose_event(spec,slot,work,viable)
    end
    if #slots>0 then steps[#steps+1]=a.let("timing.targets",a.empty()) end
    local index=0
    for _,slot in ipairs(slots) do
        if slot.kind=="event" then
            steps[#steps+1]=choose_event(spec,slot,work,viable,targets,captured(spec))
        else
            index=index+1
            steps[#steps+1]=choose(spec,slot,index)
        end
    end
    steps[#steps+1]=a.when(viable,accepted(profile,spec))
    local failure=rejected(spec)
    if spec.capture then failure[#failure+1]=capture.reject(work) end
    steps[#steps+1]=a.when(a.negate(viable),failure)
    if profile.interruption=="exclusive" then return a.exclusive(steps) end
    return a.when(true,steps)
end
