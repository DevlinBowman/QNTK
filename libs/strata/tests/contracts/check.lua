-- Compare observable results to caller-supplied expectations. Contract names
-- let reduction and fault audits distinguish an intended failure from a crash.
local C={}

function C.equal(key,actual,expected,context)
    if actual~=expected then
        local detail=context and " for ["..table.concat(context,",").."]" or ""
        error(("contract[%s] expected %s, got %s%s"):format(key,tostring(expected),tostring(actual),detail),2)
    end
end

-- Reject the declared input for its specific reason, not a later exception.
function C.rejects(reason,fn,...)
    local ok,why=pcall(fn,...)
    if ok or not tostring(why):find(reason,1,true) then
        error(("contract[refusal] expected %s, got %s"):format(reason,tostring(why)),2)
    end
end

function C.list(key,actual,expected,context)
    C.equal(key,#actual,#expected,context)
    for i,value in ipairs(expected) do
        C.equal(key,actual[i],value,context)
    end
end

function C.unchanged(key,session,before)
    C.equal(key,session:save()==before,true)
end

function C.recover(session)
    local saved=session:save()
    local restored=session:restore(saved)
    C.unchanged("restore",restored,saved)
    C.unchanged("replay",restored:replay(),saved)
    return restored
end

function C.only(session,name,since)
    local events=session:events(name,since)
    C.equal(name..".count",#events,1)
    return session:inputsAt(events[1],name),events[1]
end

-- Use only for synchronous commands without committing vetoes. The model
-- supplies admission independently of both the command and its preview.
function C.command(session,actor,command,args,reason)
    local before=session:save()
    local revision=session:revision()
    local projection=session:probe(actor,{{command=command,args=args}})[1]
    C.equal("command preview "..command,projection.ok,reason==nil)
    if reason then C.equal("preview reason",projection.reason,reason) end
    C.unchanged("probe isolation",session,before)
    local ok,why,signal=session:submit(actor,command,args)
    C.equal("execution",ok~=nil,reason==nil)
    C.equal("revision after "..command,session:revision(),revision+(reason and 0 or 1))
    if reason then C.equal("refusal class "..command,signal and signal.status,projection.status) end
    if reason then
        C.equal("rejection",why,reason)
        C.unchanged("rollback",session,before)
    end
end

-- A runtime fault carries a diagnostic, unlike an authored rejection.
function C.fault(session,actor,command,args,message)
    local before=session:save()
    local result=session:probe(actor,{{command=command,args=args}})[1]
    C.equal("fault status",result.status,"invalid")
    C.equal("fault preview",result.diagnostic.message,message)
    C.unchanged("fault probe",session,before)
    local value,why=session:submit(actor,command,args)
    C.equal("fault result",value,nil)
    C.equal("fault message",why,message)
    C.unchanged("fault rollback",session,before)
end

return C
