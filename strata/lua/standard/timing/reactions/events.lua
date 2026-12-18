-- Compile subscriptions into grouped capture and delivery rules. Wait for the
-- last sibling even if it has no subscribers. Keep independent schedulers scoped.
local sequence=require("lua.sequence")
local a=require("lua.author")
local Symbol=require("lua.symbol")
local D=require("lua.standard.definition")
local reactions=require("lua.standard.timing.reactions.dispatch")
local drain=require("lua.standard.timing.reactions.drain")
local matched=a.var("matched")

local function boundary(name,scope,settlement)
    local tail=a.get(scope,name..".tail")
    local reserved=a.negate(a.eq(tail,a.opening()))
    local idle=a.negate(a.either(a.get(scope,name..".running"),reserved))
    if settlement then idle=a.both(idle,a.negate(a.invoke(settlement..".busy"))) end
    local size=a.var("size")
    local function schedule(deferred)
        local single={a.invoke(name,a.var("since"))}
        if deferred then
            single={a.set(scope,name..".since",a.var("since")),a.set(scope,name..".tail",a.anchor())}
        end
        return a.when(a.both(matched,idle),{
            a.let("size",a.group_size(a.anchor())),
            a.when(a.eq(size,0),single),
            a.when(a.lt(0,size),{
                a.set(scope,name..".since",a.var("since")),
                a.set(scope,name..".tail",a.group_member(a.group_of(a.anchor()),size)),
            }),
        })
    end
    local function release(event)
        return D.rule("after",name..".release."..event,event,{
            a.when(a.eq(tail,a.anchor()),{
                a.let("since",a.get(scope,name..".since")),
                a.set(scope,name..".tail",a.opening()),
                a.set(scope,name..".since",a.opening()),
                a.invoke(name,a.var("since")),
            }),
        })
    end
    return {schedule=schedule,release=release,idle=idle}
end

-- The first match may itself be the final sibling. Preserve its opening
-- before any private ordering request, unless treatment is still owed.
local function opening(channel,idle)
    local size=a.var("opening.size")
    local final=a.var("opening.final")
    local last=a.group_member(a.group_of(a.anchor()),size)
    return {a.when(a.both(idle,a.negate(matched)),{
        a.let("opening.size",a.group_size(a.anchor())),
        a.let("opening.final",true),
        a.when(a.lt(0,size),{a.assign("opening.final",a.eq(a.anchor(),last))}),
        a.when(final,channel.open(a.anchor())),
    })}
end

local function capture(channel,listener,idle,deferred)
    local spec={}
    for k,v in pairs(listener) do spec[k]=v end
    spec.order=channel.profile.ordering
    if channel.open and not deferred then spec.before=opening(channel,idle) end
    spec.capture=function(...)
        return {a.emit(channel.fact,unpack(listener.arguments(...)))}
    end
    spec.after={a.assign("matched",true)}
    local steps={}
    for _,step in ipairs(sequence(listener.prepare or {},"program steps")) do steps[#steps+1]=step end
    for _,step in ipairs(reactions.on(spec).body) do steps[#steps+1]=step end
    if listener.guard~=nil then steps={a.when(listener.guard,steps)} end
    if channel.profile.interruption=="exclusive" then return a.exclusive(steps) end
    return a.when(true,steps)
end

local function subscriptions(name,channels,active,gate,triggers)
    local events,groups,rules,owners={},{},{},{}
    for _,channel in ipairs(channels) do
        for _,listener in ipairs(channel.listeners) do
            local source=assert(listener.event)
            local event=Symbol.name(source)
            if Symbol.is(source) then
                assert(not owners[event] or owners[event]==source,"foreign declaration "..source.id)
                owners[event]=source
            end
            if not groups[event] then
                events[#events+1]=event
                groups[event]={a.let("since",a.cursor()),a.let("matched",false)}
            end
            table.insert(groups[event],capture(channel,listener,gate.idle,triggers[event]))
        end
    end
    for _,event in ipairs(events) do
        local body=groups[event]
        body[#body+1]=gate.schedule(triggers[event])
        local rule=D.rule("after",name..".capture."..event,owners[event] or event,{a.when(active,body)})
        rule.beforeRule=triggers[event]
        rules[#rules+1]=rule
    end
    return rules,groups,events
end

local function tracking(name,channels)
    local tracked,ordering={},{}
    for _,channel in ipairs(channels) do
        if channel.profile.ordering~="stable" then
            for _,listener in ipairs(channel.listeners) do
                ordering[reactions.orderPrompt(listener.name)]={scheduler=name,ordering=channel.profile.ordering}
            end
        end
        if channel.admission then tracked[Symbol.name(channel.fact,"Fact")]={scheduler=name,execution=channel.profile.execution} end
    end
    return tracked,ordering
end

local function releases(book,gate,rules,groups,events,triggers)
    local released={}
    for _,event in ipairs(reactions.siblings(book,groups)) do
        rules[#rules+1]=gate.release(event)
        released[event]=true
    end
    for _,event in ipairs(events) do
        if triggers[event] and not released[event] then
            rules[#rules+1]=gate.release(event)
        end
    end
end

return function(name,book,spec,channels)
    local active=spec.active
    if active==nil then active=true end
    local scope=assert(spec.scope,"missing scheduling scope")
    local key=spec.settlement
    if type(key)=="table" then key=assert(key.name,"expected settlement declaration") end
    local gate=boundary(name,scope,key)
    local settlements=book.records and book.records.Settlement
    local settlement=settlements and settlements[key]
    local triggers=settlement and settlement.triggers or {}
    local rules,groups,events=subscriptions(name,channels,active,gate,triggers)
    local tracked,ordering=tracking(name,channels)
    if key then
        local signal=key..".settled"
        assert(not groups[signal],"settlement release is reserved for delivery")
        local pending=false
        for _,channel in ipairs(channels) do
            pending=a.either(pending,a.lt(0,a.event_count(channel.fact,a.arg("since"))))
        end
        -- Tracked receipts need a disposition even when settlement ended play.
        local available=next(tracked) and gate.idle or a.both(active,gate.idle)
        rules[#rules+1]=D.rule("after",name..".resume",signal,{
            a.when(available,{a.when(pending,{a.invoke(name,a.arg("since"))})}),
        })
    end
    releases(book,gate,rules,groups,events,triggers)
    local routes={}
    local defs={drain(name,scope,channels,active,spec.limit or 65536)}
    for _,channel in ipairs(channels) do
        for _,handler in ipairs(channel.handlers or {}) do defs[#defs+1]=handler end
        for _,route in ipairs(channel.routes or {}) do routes[#routes+1]=route end
        defs[#defs+1]=D.fact(channel.fact,channel.params or "")
    end
    return {definitions=defs,routes=routes,rules=rules,records={TimingCapture=tracked,TimingOrder=ordering},fields={
        {name..".running","bool",false},{name..".tail","event",0},{name..".since","event",0},
    }}
end
