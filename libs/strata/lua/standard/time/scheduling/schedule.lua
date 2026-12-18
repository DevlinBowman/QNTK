-- Arm a delayed or recurring occurrence against a clock or any typed signal.
-- Advance the registration before publication so a listener can cancel or renew it.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local boundary=require("lua.standard.time.scheduling.boundary")
local subject,ticks,uses=a.arg("subject"),a.arg("ticks"),a.arg("uses")

local function clear(s,id)
    local reset={a.set(id,s.due,0),a.set(id,s.count,0)}
    if not s.queued then reset[#reset+1]=a.set(id,s.origin,a.opening()) end
    return reset
end

-- Each queued use has its own source. The outstanding registrations are
-- exactly the newest N receipts for this subject, including after cancellation.
local function origin(s,id)
    if not s.queued then return a.get(id,s.origin) end
    local receipt=a.history_by(s.enqueued,"subject",id,a.get(id,s.count))
    return a.event_arg(s.enqueued,receipt,"origin")
end

local function enqueue(s)
    local count=a.get(subject,s.count)
    local now=s.clock.count(subject)
    return R.action(s.name..".enqueue",{
        params="subject:ref",public=false,
        requires={{"range",a.lt(count,a.sub(2147483647,now)),parameter="subject"}},
        apply={
            a.when(a.eq(count,0),{a.set(subject,s.due,a.add(now,1))}),
            a.set(subject,s.count,a.add(count,1)),
            a.emit(s.enqueued,subject,a.anchor()),
        },
    })
end

local function start(s)
    if s.queued then return enqueue(s) end
    local now=s.clock.count(subject)
    return R.action(s.name..".start",{
        params="subject:ref ticks:int uses:int",public=false,
        requires={
            {"positive",a.lt(0,ticks),parameter="ticks"},
            {"nonnegative",a.negate(a.lt(uses,0)),parameter="uses"},
            {"range",a.negate(a.lt(a.sub(2147483647,now),ticks)),parameter="ticks"},
        },
        apply={
            a.set(subject,s.origin,a.anchor()),a.set(subject,s.count,uses),
            a.set(subject,s.due,a.add(now,ticks)),
        },
    })
end

local function cancel(s)
    return R.action(s.name..".cancel",{
        params="subject:ref",public=false,
        requires={{"active",a.lt(0,a.get(subject,s.due)),parameter="subject"}},
        apply={
            a.let("previous",origin(s,subject)),
            a.batch(clear(s,subject)),a.emit(s.cancelled,a.id(subject),a.var("previous")),
        },
    })
end

local function deliver(s,id)
    local due,left=a.get(id,s.due),a.get(id,s.count)
    local final=a.var("timer.final")
    local repeatable=a.both(a.lt(0,due),a.negate(a.lt(s.clock.count(id),due)))
    local steps={
        a.let("timer.boundary",s.clock.at(id,due)),
        a.let("timer.origin",origin(s,id)),
        a.let("timer.final",a.eq(left,1)),
        a.when(final,{a.batch(clear(s,id))}),
        a.when(a.negate(final),{
            a.set(id,s.due,a.add(due,s.interval)),
            a.when(a.lt(0,left),{a.set(id,s.count,a.sub(left,1))}),
        }),
        a.emit(s.fired,id,a.var("timer.boundary"),a.var("timer.origin"),final),
        a.let("timer.more",false),
        a.when(a.live(id),{a.assign("timer.more",repeatable)}),
    }
    -- Earlier listeners may publish later boundaries before this listener runs.
    return {a.mandatory({a.stabilize(s.limit,steps,a.var("timer.more"))})}
end

local function construct(name,spec)
    local period=spec.interval or 1
    assert(type(period)=="number" and period>0 and period%1==0 and period<=2147483647,"invalid interval")
    local s={name=name,clock=boundary.new(spec),count=spec.countField or name..".uses",
        due=name..".due",origin=name..".origin",limit=spec.limit or 65536,interval=period}
    assert(spec.queued==nil or type(spec.queued)=="boolean","invalid queue policy")
    s.queued=spec.queued or false
    assert(not s.queued or period==1,"queued schedules consume one per occurrence")
    s.enqueued,s.fired,s.cancelled=name..".enqueued",name..".fired",name..".cancelled"
    local due=a.get(subject,s.due)
    local active=D.query(name..".active","subject:ref","bool",a.lt(0,due))
    local remaining=D.query(name..".remaining","subject:ref","int",a.max(0,a.sub(due,s.clock.count(subject))))
    local usesLeft=D.query(name..".uses","subject:ref","int",a.get(subject,s.count))
    local source=D.guarded_query(name..".origin","subject:ref","event",a.lt(0,due),origin(s,subject),a.opening())
    local book=boundary.timer({
        fields={{s.due,"int",0},{s.count,"int",0}},
        records={Schedule={[name]={signal=s.clock.name,key=s.clock.key,interval=period,count=s.count,queued=s.queued}}},
        definitions={
            D.fact(s.fired,"subject:ref boundary:event origin:event final:bool"),
            D.fact(s.cancelled,"subject:id origin:event"),
            active,remaining,usesLeft,
        },
        rules={boundary.listen(name..".tick",s.clock,s.due,function(id) return deliver(s,id) end)},
    },start(s),cancel(s),remaining,s.queued)
    book.fired,book.cancelled=s.fired,s.cancelled
    book.active,book.uses,book.origin=D.invoker(active),D.invoker(usesLeft),D.invoker(source)
    if s.queued then
        book.enqueued=s.enqueued
        book.definitions[#book.definitions+1]=D.fact(s.enqueued,"subject:ref origin:event")
    else
        book.fields[#book.fields+1]={s.origin,"event",0}
    end
    book.definitions[#book.definitions+1]=source
    -- A larger atomic transition can clear a schedule with its other writes.
    book.clear=function(id) return clear(s,id) end
    return book
end
return require("lua.authoring.arguments").call("S.Time.schedule",construct)
