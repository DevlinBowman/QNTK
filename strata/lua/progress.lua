-- Classify progress only from the host that owns the complete release model.
-- Observation never drives the game, repeats a failed input or changes its verdict.
local M={}

function M.assess(s,e)
    if not e or e.revision~=s:revision() or e.terminal~=false then return end
    if e.automatic~=0 or e.wakeups~=0 or e.viable~=0 then return end
    local result={category="progress",stage="settlement",revision=e.revision,
        outcome="unchanged",viable=0,automatic=0,wakeups=0,code="progress.suspected"}
    if e.request then
        local pending=s:pending(e.chooser)
        if not pending or pending.id~=e.request then return end
        result.request,result.chooser,result.operation=e.request,e.chooser,pending.name
        if e.complete==true and e.mandatory==true then result.code="progress.continuation_stalled" end
    elseif e.complete==true and e.allActors==true and not s:pending_actor() then
        result.code="progress.session_stalled"
    end
    return result
end

local function observe(s)
    return M.assess(s,s.progressObserver(s))
end

local function publish(s,result)
    local reports=s.reports or {}
    local prior=reports[1]
    if prior and prior.stage=="settlement" then table.remove(reports,1) end
    if result then
        result.cause=reports[1]
        table.insert(reports,1,result)
        reports[9]=nil
    end
    s.reports=reports
end

function M.check(s)
    if not s.progressObserver then
        if s.reports then publish(s,nil) end
        return
    end
    s.observing=true
    local ok,result=pcall(observe,s)
    s.observing=nil
    if not ok then
        result={category="fault",code="progress.observer_failed",stage="settlement",
            revision=s:revision(),message=tostring(result)}
    end
    publish(s,result)
end

function M.advertised(s,command,revision)
    local cause=s:diagnostic()
    s.reports={{category="progress",code="route.failed",stage="submission",
        input=command,outcome="rolled_back",revision=revision,cause=cause}}
end

return M
