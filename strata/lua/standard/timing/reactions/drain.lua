-- Drain frozen journal windows in waves. An Immediate earned during queued
-- admission runs before the next sibling. Resume at the exact captured receipt.
local a=require("lua.author")
local Symbol=require("lua.symbol")
local D=require("lua.standard.definition")
local capture=require("lua.standard.timing.reactions.capture")
local through=a.var("through")
local cut=a.var("queuedThrough")

local function cursor(channel)
    return Symbol.name(channel.fact,"Fact")..".cursor"
end

local function waiting(channels)
    local pending=false
    for _,channel in ipairs(channels) do
        local newer=a.earlier(a.var(cursor(channel)),a.history(channel.fact))
        pending=a.either(pending,newer)
    end
    return pending
end

local function deliver(channel,active)
    local receipt=a.var("receipt")
    local function read(field) return a.event_arg(channel.fact,receipt,field) end
    local steps=channel.deliver(read,receipt)
    if channel.admission then
        local linked=a.negate(a.eq(capture.lookup(receipt),a.opening()))
        steps={a.when(true,steps),a.guard(linked,"missing capture disposition")}
    end
    if channel.profile.interruption=="exclusive" then steps={a.exclusive(steps)} end
    return a.when(active,steps)
end

-- When a speed cannot be interrupted by a higher one, a native frozen range
-- gives the whole pass one indexed traversal.
local function batch(steps,channels,active)
    for _,channel in ipairs(channels) do
        local key=cursor(channel)
        local apply={deliver(channel,active)}
        if channel.admission and active~=true then
            table.insert(apply,1,a.when(a.negate(active),{capture.stop(a.var("receipt"))}))
        end
        steps[#steps+1]=a.events(channel.fact,"receipt",a.var(key),through,apply)
        steps[#steps+1]=a.assign(key,through)
    end
end

-- Count from the live tail to find the oldest unseen receipt. Reads are
-- indexed even if another channel adds new receipts during a private choice.
local function admit(channel,active,clear)
    local key=cursor(channel)
    local tail=a.event_count(channel.fact,a.var(key))
    local count=a.sub(tail,a.event_count(channel.fact,cut))
    local left=a.var("remaining")
    local more=a.lt(0,left)
    local step={
        a.let("receipt",a.history(channel.fact,tail)),
        deliver(channel,active),
        a.assign(key,a.var("receipt")),
        a.assign("remaining",a.sub(left,1)),
    }
    return a.when(active,{
        a.let("remaining",count),
        a.when(a.both(more,clear),{a.stabilize(left,step,a.both(more,a.both(active,clear)))}),
        a.when(more,{a.assign("interrupted",true)}),
    })
end

-- Keep the original cutoff across mandatory waves. New admissions go behind
-- every channel's older siblings, including those not reached before the pause.
local function mixed(now,later,active)
    local clear=a.negate(waiting(now))
    local steps={
        a.when(a.eq(cut,a.opening()),{a.assign("queuedThrough",through)}),
        a.let("interrupted",false),
    }
    for _,channel in ipairs(later) do steps[#steps+1]=admit(channel,active,clear) end
    steps[#steps+1]=a.when(a.negate(a.var("interrupted")),{a.assign("queuedThrough",a.opening())})
    return a.when(a.both(active,clear),steps)
end

-- A stop inside a wave also closes later channels and captures newer than
-- the frozen window. Cursors exclude every receipt already visited.
local function stopped(body,channels,active)
    if active==true then return end
    local close={}
    for _,channel in ipairs(channels) do
        if channel.admission then
            close[#close+1]=a.events(channel.fact,"skipped",a.var(cursor(channel)),a.cursor(),{
                capture.stop(a.var("skipped")),
            })
        end
    end
    if #close>0 then body[#body+1]=a.when(a.negate(active),close) end
end

return function(name,scope,channels,active,limit)
    local now,later={},{}
    local body={a.set(scope,name..".running",true)}
    for _,channel in ipairs(channels) do
        local group=channel.profile.execution=="immediate" and now or later
        group[#group+1]=channel
        body[#body+1]=a.let(cursor(channel),a.arg("since"))
    end
    local pass={a.let("through",a.cursor())}
    batch(pass,now,active)
    if #now==0 then batch(pass,later,active)
    elseif #later>0 then
        body[#body+1]=a.let("queuedThrough",a.opening())
        pass[#pass+1]=mixed(now,later,active)
    end
    body[#body+1]=a.stabilize(limit,pass,a.both(active,waiting(channels)))
    stopped(body,channels,active)
    body[#body+1]=a.set(scope,name..".running",false)
    return D.procedure(name,"since:event",{a.mandatory(body)})
end
