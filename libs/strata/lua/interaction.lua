-- Provide detached projections and chooser-specific responses without publishing the trusted journal.
local ffi = require("ffi")
local checkpoints=require("lua.checkpoints")

local function evidence(Session, ok, number)
    function Session:work_state(event)
        local info=ffi.new("st_work_progress")
        ok(self.lib,self.lib.st_work_state(self.handle,number(event),info))
        return {status=ffi.string(info.status),transition=info.transition,decision=info.decision,
            completion=info.completion,request=info.request}
    end

    function Session:work_issue(work,ordinal)
        ordinal=number(ordinal or 1)
        assert(ordinal>0,"expected positive issue ordinal")
        local out=ffi.new("st_event[1]")
        ok(self.lib,self.lib.st_work_issue(self.handle,number(work),ordinal,out))
        local event=tonumber(out[0])
        if event==0 then return end
        local row=self:occurrence(event)
        return {event=event,work=work,kind=row.kind,operation=row.name,reason=row.reason,
            ability=row.reference,source=row.source,inputs=row.inputs}
    end
    function Session:work_control(event,through)
        local info=ffi.new("st_work_control_info")
        ok(self.lib,self.lib.st_work_control(self.handle,number(event),number(through or 0),info))
        return {initial=info.initial,controller=info.controller,handoff=info.handoff,count=info.count}
    end

end

local function currentWork(Session,ok,number)
    -- Resolution consumes the pending item. Its removal records the final
    -- arguments and controller, including edits made since enqueue.
    function Session:resolving()
        local out=ffi.new("st_event[1]")
        ok(self.lib,self.lib.st_resolving_work(self.handle,out))
        local work=out[0]
        if work==0 then return end
        local state=self:work_state(work)
        local row=self:entry(self:position(state.transition))
        local request=self:entry(self:position(state.request))
        return {work=work,transition=state.transition,name=row.name,args=row.args,inputs=self:inputs(row),controller=row.after,
            position=row.before,prompt=request.name,selecting=request.reference~=0}
    end

    function Session:work(event)
        local info=ffi.new("st_work_info")
        local function read(args,capacity)
            ok(self.lib,self.lib.st_work(self.handle,number(event),info,args,capacity))
        end
        read(nil,0)
        local buffer=ffi.new("int32_t[?]",math.max(1,info.argc))
        if info.argc>0 then read(buffer,info.argc) end
        local args={}
        for i=1,info.argc do args[i]=buffer[i-1] end
        local row={name=ffi.string(info.name),controller=info.controller,link=info.link,depth=info.depth,args=args}
        row.inputs=self:inputs(row)
        return row
    end

end

local function recent(Session,ok,number)
    function Session:recent(names,limit,through)
        assert(type(names)=="table" and #names>0,"expected event names")
        require("lua.sequence")(names,"event names")
        assert(type(limit)=="number" and limit>=0 and limit<=65536 and limit%1==0,"invalid event limit")
        local count=#names
        local keys=ffi.new("const char *[?]",count)
        for i=1,count do
            keys[i-1]=self.signatures:program(names[i])
        end
        local handles,total=ffi.new("st_event[?]",math.max(1,limit)),ffi.new("uint32_t[1]")
        ok(self.lib,self.lib.st_recent(self.handle,keys,count,number(through or self:event()),handles,limit,total))
        local items={}
        for i=1,math.min(limit,total[0]) do items[i]=handles[i-1] end
        return items,total[0]
    end

end

local function lookups(Session,ok,number)
    local function results(read)
        local count=ffi.new("uint32_t[1]")
        read(nil,0,count)
        if count[0]==0 then return {} end
        local out,result=ffi.new("int32_t[?]",count[0]),{}
        read(out,count[0],count)
        for i=1,count[0] do result[i]=out[i-1] end
        return result
    end

    local symbol=require("lua.symbol")
    function Session:entities()
        return results(function(out,capacity,count)
            ok(self.lib,self.lib.st_entities(self.handle,out,capacity,count))
        end)
    end

    function Session:find(field,value,other,match)
        assert((other==nil)==(match==nil),"expected a complete second match")
        local second=other and symbol.name(other)
        return results(function(out,capacity,count)
            ok(self.lib,self.lib.st_find(self.handle,symbol.name(field),number(value),second,
                other and number(match) or 0,out,capacity,count))
        end)
    end

    function Session:outcomes(completion,operation,distinct)
        local name=self.signatures:program(operation)
        assert(distinct==nil or (type(distinct)=="string" and distinct~="" and not distinct:find("%z")),
            "expected a distinct argument")
        return results(function(out,capacity,count)
            ok(self.lib,self.lib.st_outcomes(self.handle,number(completion),name,distinct,out,capacity,count))
        end)
    end

    function Session:events(name,since,through,by,value)
        assert((by==nil)==(value==nil),"expected event argument and value")
        if by~=nil then assert(type(by)=="string" and not by:find("%z"),"invalid event argument") end
        local start,stop=number(since or 0),number(through or self:event())
        name=self.signatures:program(name)
        return results(function(out,capacity,count)
            if by then
                ok(self.lib,self.lib.st_events_by(self.handle,name,by,number(value),start,stop,out,capacity,count))
            else
                ok(self.lib,self.lib.st_events(self.handle,name,start,stop,out,capacity,count))
            end
        end)
    end

end

local function projections(Session, ok, number)
    function Session:items(list)
        local out, values = ffi.new("int32_t[1]"), {}
        ok(self.lib, self.lib.st_list_item(self.handle, list, 0, out))
        for i = 1, out[0] do
            ok(self.lib, self.lib.st_list_item(self.handle, list, i, out))
            values[i] = out[0]
        end
        return values
    end

    function Session:projection_kind(name,query)
        local kind=ok(self.lib,self.lib.st_projection_kind(self.handle,name,query and 1 or 0))
        if kind==ffi.C.ST_ENTITY_REF then return "entity" end
        if kind==ffi.C.ST_EVENT_REF then return "event" end
        if kind==ffi.C.ST_EVENT_LIST then return "event_list" end
        if kind==ffi.C.ST_REF_LIST then return "list" end
        return "value"
    end

    function Session:project(viewer, id, field)
        local out = ffi.new("int32_t[1]")
        if self.lib.st_project(self.handle, number(viewer), number(id), field, out) == 0 then return nil end
        return out[0]
    end

    function Session:project_many(viewer,fields)
        local rows=ffi.new("st_field_read[?]",math.max(1,#fields))
        for i,item in ipairs(fields) do
            rows[i-1].entity=number(item.entity)
            rows[i-1].field=item.field
        end
        ok(self.lib,self.lib.st_project_many(self.handle,number(viewer),rows,#fields))
        local result={}
        for i=1,#fields do
            if rows[i-1].visible~=0 then result[i]=rows[i-1].value end
        end
        return result
    end

end

-- Only the procedure issuing this request can supply its option labels.
local function prompt(session,request)
    local name=ffi.string(request.name)
    if not session:has_record("Selection",name) then return name end
    local parent=session:entry(tonumber(request.id)).parent
    if parent==0 then return name end
    local owner=session:entry(parent)
    if owner.kind~="begin" or owner.name~=name then return name end
    local record=session:record("Selection",owner.name)
    if record.mode=="options" then return record.prompt,record.options end
    return name
end

local function decisions(Session,ok,number)
    function Session:pending_actor()
        local actor=ffi.new("int32_t[1]")
        ok(self.lib,self.lib.st_pending_actor(self.handle,actor))
        if actor[0]~=0 then return actor[0] end
    end

    function Session:pending(actor)
        local out = ffi.new("st_offer[1]")
        ok(self.lib, self.lib.st_pending(self.handle, number(actor), out))
        local q = out[0]
        if q.id == 0 then return nil end
        local work=ffi.new("st_event[1]")
        ok(self.lib,self.lib.st_pending_work(self.handle,number(actor),work))
        local events=q.list~=0 and ok(self.lib,self.lib.st_pending_kind(self.handle,number(actor)))==ffi.C.ST_EVENT_LIST
        local policy=ok(self.lib,self.lib.st_pending_requirement(self.handle,number(actor)))
        local name,options=prompt(self,q)
        return {requirement=policy==ffi.C.ST_MAY and "may" or "must",id = tonumber(q.id), revision = tonumber(q.revision), name = name,options=options,kind=events and "event" or nil,
            event=self:event(tonumber(q.id)),
            declineOnly = policy==ffi.C.ST_MAY and q.list==0 and q.low>q.high or nil,
            work = work[0] ~= 0 and work[0] or nil, min = q.low, max = q.high, choices = q.list ~= 0 and self:items(q.list) or nil}
    end
end
return function(Session,wrap,ok,number)
    checkpoints(Session,wrap,ok)
    evidence(Session,ok,number)
    currentWork(Session,ok,number)
    recent(Session,ok,number)
    lookups(Session,ok,number)
    projections(Session,ok,number)
    decisions(Session,ok,number)
end
