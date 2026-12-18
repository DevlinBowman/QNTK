-- Use the journal as the clock. A keyed signal advances only the named
-- subject. A global signal visits the indexed bucket due at this occurrence.
local a=require("lua.author")
local D=require("lua.standard.definition")
local B={}

function B.new(spec)
    assert((spec.clock~=nil)~=(spec.event~=nil),"supply a clock stage or an event")
    local signal,key=spec.event,spec.key
    if spec.clock then
        assert((spec.stage~=nil)~=(spec.scope~=nil),"supply one clock stage or scope")
        if spec.scope then
            local scope=assert(spec.clock.scopes[spec.scope],"unknown duration scope")
            assert(spec.edge=="entered" or spec.edge=="exited","expected entered or exited")
            signal=scope[spec.edge]
        else
            assert(not spec.edge,"edge requires a scope")
            signal=assert(spec.clock.stages[spec.stage],"unknown duration stage").signal
        end
    end
    local function count(unit,since)
        if key then return a.count_by(signal,key,unit,since) end
        return a.event_count(signal,since)
    end
    local function at(unit,ordinal)
        local n=a.add(a.sub(count(unit),ordinal),1)
        if key then return a.history_by(signal,key,unit,n) end
        return a.history(signal,n)
    end
    return {count=count,at=at,signal=signal,name=require("lua.symbol").name(signal),key=key}
end

-- Both deadlines and repeating schedules own a registration, a cancellation
-- and a remaining-time query. Only queued schedules accept enqueue.
function B.timer(base,registration,cancel,remaining,queued)
    local book=D.compose(base,registration,cancel)
    local key=queued and "enqueue" or "start"
    book[key],book.cancel=registration.invoke,cancel.invoke
    book.allowed={[key]=registration.allowed,cancel=cancel.allowed}
    book.remaining=D.invoker(remaining)
    return book
end

function B.listen(name,clock,field,deliver)
    local item=a.var("timer.subject")
    local subject=clock.key and a.arg(clock.key)
    local ordinal=a.sub(clock.count(subject),clock.count(subject,a.anchor()))
    local due=a.eq(a.get(item,field),a.var("timer.ordinal"))
    local steps={a.when(a.live(item),{a.when(due,deliver(item))})}
    local body={a.let("timer.ordinal",ordinal)}
    if subject then
        body[#body+1]=a.let("timer.subject",subject)
        body[#body+1]=steps[1]
    else
        body[#body+1]=a.each(a.lookup(field,a.var("timer.ordinal")),"timer.subject",steps)
    end
    return D.rule("after",name,clock.signal,body)
end
return B
