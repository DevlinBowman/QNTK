-- Build typed queries and actions from journal evidence. Selector functions run only during catalog compilation.
local sequence=require("lua.sequence")
local a = require("lua.author")
local reduce=require("lua.standard.collections.reduction")
local measure=require("lua.standard.history.measure")
local observation=require("lua.standard.history.observation")
local H = {key=observation.key}

function H.repeat_latest(names)
    local latest = a.opening()
    for _,name in ipairs(sequence(names,"event names")) do latest=a.latest(latest,a.history(name)) end
    local chosen = a.var("chosenCompletion")
    local steps = {a.let("chosenCompletion",latest),a.guard(a.earlier(a.opening(),chosen),"nothing to repeat")}
    for _,name in ipairs(sequence(names,"event names")) do
        table.insert(steps,a.when(a.eq(chosen,a.history(name)),{a.again(name,chosen)}))
    end
    return steps
end

function H.copy_at(position,source,destination,keys)
    local changes={}
    for _,field in ipairs(sequence(keys,"fields")) do
        table.insert(changes,a.set(destination,field,a.at(position,source,field)))
    end
    return a.batch(changes)
end

-- A named opening suffices for flat periods. For nested periods, the close must identify its opening.
function H.previous(first,last,openingKey)
    return {first=assert(first),last=assert(last),openingKey=openingKey}
end

function H.interval(start,stop)
    return {since=assert(start),through=assert(stop)}
end

function H.current(first)
    return {first=assert(first)}
end

local function bounds(period)
    if not period then return a.opening(),a.cursor(),true end
    if period.since then
        return period.since,period.through,a.earlier(period.since,period.through)
    end
    local first=assert(period.first,"expected opening event")
    if not period.last then
        local start=a.history(first)
        return start,a.cursor(),a.is_event(first,start)
    end
    local stop=a.history(period.last)
    if period.openingKey then
        local start=a.event_arg(period.last,stop,period.openingKey)
        local pair=a.and_then(a.is_event(first,start),a.earlier(start,stop))
        return start,stop,a.and_then(a.is_event(period.last,stop),pair)
    end
    local start=a.history_through(first,stop)
    return start,stop,a.is_event(first,start)
end

-- Trusted predicates may inspect the recorded arguments or project a
-- property as it stood at this exact occurrence, independently of live state.
function H.occurrence(event,position)
    local row={event=event,position=position}
    function row:work() return a.work_of(position) end
    function row:field(key) return a.event_arg(event,position,key) end
    function row:at(subject,field)
        local present=a.existed(position,subject)
        self.available=self.available and a.and_then(self.available,present) or present
        return a.at(position,subject,field)
    end
    -- Existing reductions call the reader directly by argument name.
    return setmetatable(row,{__call=row.field})
end

local function query(name,params,spec,initial,prepare)
    local pos=a.var("position")
    local row=H.occurrence(spec.event,pos)
    assert(not spec.during or not (spec.since or spec.through),"conflicting history bounds")
    assert((spec.by==nil)==(spec.match==nil),"expected both argument and match")
    local start,stop,valid=bounds(spec.during)
    start,stop=spec.since or start,spec.through or stop
    local function iterate(steps)
        local loop
        if spec.by then
            local bucket=a.events_by(spec.event,spec.by,spec.match,start,stop)
            if prepare then
                local prior=a.var("prior")
                loop=a.when(valid,{
                    a.let("prior",bucket),
                    a.when(a.lt(0,a.count(prior)),{prepare,a.each(prior,"position",steps)}),
                })
            else loop=a.each(bucket,"position",steps) end
        else
            loop=a.events(spec.event,"position",start,stop,steps)
        end
        if spec.during then return a.when(valid,{loop}) end
        return loop
    end
    local matches=spec.where and spec.where(row,pos)
    local value=spec.value and spec.value(row,pos)
    if row.available then
        if matches==nil then matches=row.available else matches=a.and_then(row.available,matches) end
    end
    local query=reduce(name,params,spec.reduce,iterate,matches,value,pos,initial)
    if not row.available then query.reduction=measure.query(name,params,spec,value,pos) end
    return query
end

function H.query(name,params,spec)
    return query(name,params,spec)
end

function H.visits(name,spec)
    return observation.visits(name,spec,query)
end

-- Pure existence needs only two suffix counts. A further predicate walks
-- the matching argument bucket within the interval, never the entire journal.
function H.occurred(record,subject,origin)
    local allowed={event=true,by=true,identity=true,during=true,where=true}
    for key in pairs(record) do assert(allowed[key],"unknown history constraint "..key) end
    local event=assert(record.event,"expected an event")
    local key=assert(record.by or event.subject,"missing event subject")
    local value=subject
    local identity=record.identity or event.identity
    assert(not identity or identity=="id" or identity=="ref","invalid event subject type")
    if identity=="id" then value=a.id(subject) end
    local start,stop,valid=bounds(record.during)
    if record.where then
        local row=H.occurrence(event,a.var("history.match"))
        local events=a.events_by(event,key,value,start,stop)
        local test=record.where(row,subject,origin)
        assert(test~=nil,"missing occurrence predicate")
        if row.available then test=a.and_then(row.available,test) end
        return a.and_then(valid,a.any(events,"history.match",test))
    end
    local compact=measure.expression(event,"any",key,value,record.during)
    local before=record.during and (record.during.last or record.during.through) and a.count_by(event,key,value,stop) or 0
    local test=a.and_then(valid,a.lt(before,a.count_by(event,key,value,start)))
    test.reduction=compact
    return test
end
return require("lua.authoring.arguments").exports("S.History.",H)
