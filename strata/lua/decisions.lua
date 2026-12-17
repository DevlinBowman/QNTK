-- Marshal one batch of independent proposals and detach trusted rule signals from the native catalog.
-- Keep the existing success value and failure string for callers that do not need structured feedback.
local ffi=require("ffi")
local sequence=require("lua.sequence")
local progress=require("lua.progress")
local diagnostics=require("lua.diagnostics")
local names={[ffi.C.ST_ALLOWED]="allowed",[ffi.C.ST_WAITING]="waiting",
    [ffi.C.ST_BLOCKED]="blocked",[ffi.C.ST_VETOED]="vetoed",[ffi.C.ST_INVALID]="invalid"}

local function viable(status)
    return status==ffi.C.ST_ALLOWED or status==ffi.C.ST_WAITING
end

local function verdict(item)
    local result={status=names[item.status],ok=viable(item.status)}
    if item.takeback~=0 then result.takeback=true end
    if item.operation~=nil then result.operation=ffi.string(item.operation) end
    if item.reason~=nil then result.reason=ffi.string(item.reason) end
    if item.parameter~=nil then
        result.parameter=ffi.string(item.parameter)
        result.requested,result.effective=item.requested,item.effective
    end
    return result
end

local function outcome(self,status,value,signal)
    local failure=status==0 and ffi.string(self.lib.st_error())
    diagnostics.capture(self)
    local report=self.reports and self.reports[1]
    progress.check(self)
    if failure then return nil,failure end
    if signal[0].status==ffi.C.ST_BLOCKED or signal[0].status==ffi.C.ST_VETOED then
        local bounce=verdict(signal[0])
        if signal[0].status==ffi.C.ST_VETOED then
            bounce.committed=true
            bounce.source=report.subject
        end
        return nil,bounce.reason,bounce
    end
    return value[0]
end

local function pack(signatures,candidates,number)
    local total=0
    sequence(candidates,"candidates")
    local rows=ffi.new("st_candidate[?]",math.max(1,#candidates))
    local ordered={}
    for i,c in ipairs(candidates) do
        assert((c.command~=nil)~=(c.query~=nil),"expected one command or query")
        local name,args=signatures:arguments(c.command or c.query,c.args)
        local row=rows[i-1]
        row.name,row.query=name,c.query and 1 or 0
        ordered[i]=args
        total=total+#args
    end
    local values=ffi.new("int32_t[?]",math.max(1,total))
    local cursor=0
    for i,args in ipairs(ordered) do
        local row=rows[i-1]
        row.values,row.count=values+cursor,#args
        for _,arg in ipairs(args) do
            values[cursor]=number(arg)
            cursor=cursor+1
        end
    end
    return rows,values
end

local function evaluate(self,actor,candidates,revision,number,ok,results)
    local rows,values=pack(self.signatures,candidates,number)
    local out=ffi.new("st_verdict[?]",math.max(1,#candidates))
    if not results then
        ok(self.lib,self.lib.st_probe(self.handle,revision,number(actor),rows,#candidates,out))
        return out
    end
    -- Bound scratch space even when the caller submits thousands of independent candidates.
    local capacity=math.max(1,math.min(128,#candidates))
    local evidence=ffi.new("st_diagnostic[?]",capacity)
    for start=0,math.max(0,#candidates-1),capacity do
        local n=math.min(capacity,#candidates-start)
        ok(self.lib,self.lib.st_probe_detailed(self.handle,revision,number(actor),rows+start,n,out+start,evidence))
        for j=0,n-1 do
            local result=verdict(out[start+j])
            result.diagnostic=diagnostics.read(evidence[j])
            if result.status=="vetoed" then result.source=result.diagnostic.subject end
            results[start+j+1]=result
        end
    end
end

local function install_queries(Session,ok,number)
    function Session:watch_progress(observer)
        assert(observer==nil or type(observer)=="function","expected a progress observer")
        assert(not self.observing,"progress observation is read-only")
        self.progressObserver=observer
        progress.check(self)
        return self
    end

    function Session:diagnostic(offset)
        return self.reports and self.reports[1+(offset or 0)]
    end

    function Session:lookup_stats()
        local stats=ffi.new("st_lookup_counts[1]")
        ok(self.lib,self.lib.st_lookup_stats(self.handle,stats))
        local v=stats[0]
        return {revision=tonumber(v.revision),evaluated=tonumber(v.evaluated),
            reused=tonumber(v.reused),retained=tonumber(v.retained)}
    end

    function Session:clear_lookups()
        ok(self.lib,self.lib.st_clear_lookups(self.handle))
    end

    function Session:viability(actor,candidates,revision)
        revision=revision or self:revision()
        local out=evaluate(self,actor,candidates,revision,number,ok)
        local mask={revision=revision,waiting={},invalid={},vetoed={}}
        for i=1,#candidates do
            local status=out[i-1].status
            mask[i]=viable(status)
            if status==ffi.C.ST_WAITING then mask.waiting[i]=true end
            if status==ffi.C.ST_VETOED then mask.vetoed[i]=true end
            if status==ffi.C.ST_INVALID then mask.invalid[i]=true end
        end
        return mask
    end

    function Session:probe(actor,candidates,revision)
        revision=revision or self:revision()
        local results={revision=revision}
        evaluate(self,actor,candidates,revision,number,ok,results)
        return results
    end

end

return function(Session,ok,number,parameters)
    install_queries(Session,ok,number)
    function Session:submit(actor,command,args,revision)
        assert(not self.observing,"progress observation is read-only")
        local out,signal=ffi.new("int32_t[1]"),ffi.new("st_verdict[1]")
        command,args=self.signatures:arguments(command,args)
        local status=self.lib.st_try_submit(self.handle,revision or self:revision(),
            number(actor),command,parameters(args),#args,out,signal)
        return outcome(self,status,out,signal)
    end

    function Session:decline(actor,offer)
        assert(not self.observing,"progress observation is read-only")
        local out,signal=ffi.new("int32_t[1]"),ffi.new("st_verdict[1]")
        local status=self.lib.st_try_decline(self.handle,offer.revision,number(actor),offer.id,out,signal)
        return outcome(self,status,out,signal)
    end

    function Session:answer(actor,offer,choice)
        assert(not self.observing,"progress observation is read-only")
        local out,signal=ffi.new("int32_t[1]"),ffi.new("st_verdict[1]")
        local status=self.lib.st_try_answer(self.handle,offer.revision,number(actor),
            offer.id,number(choice),out,signal)
        return outcome(self,status,out,signal)
    end
end
