-- Present the published visit, active holds and actor's actual priority rights
-- from the match's compiled checks. Keep private answers outside this view.
local returns=require("lua.standard.time.clock.returns")

local function authority(session,actor,pending,state)
    if not pending or not pending.priority or state=="setup" or state=="complete" then return end
    local p=session:record("Priority",pending.priority)
    return {canPass=session:query(actor,p.canPass,{})==1,canDeclare=session:query(actor,p.canDeclare,{})==1}
end

local function holds(session,actor,record,state)
    local active={}
    if state=="held" then
        for key,query in pairs(record.holds) do
            if session:query(actor,query,{})==1 then active[key]=true end
        end
    end
    return active
end

return function(session,actor,name)
    local record=session:record("Match",name)
    local state=record.states[session:query(actor,record.status,{})]
    local current=session:query(actor,record.clock..".stage",{})
    local stage=session:record(record.clock..".index",tostring(current)).name
    local boundary=session:query(actor,record.clock..".boundary",{})
    local metadata=session:record(record.clock,stage)
    local visits={}
    if boundary~=0 then
        visits[stage]=boundary
        for i=1,#metadata.path-1 do
            local scope=metadata.path[i]
            visits[scope]=session:query(actor,record.clock..".visit."..scope,{})
        end
    end
    local frame=metadata.returnFrame and session:query(actor,metadata.returnFrame,{})
    return {state=state,stage=stage,step=record.steps[stage],boundary=boundary,visits=visits,
        authority=authority(session,actor,record.pending,state),holds=holds(session,actor,record,state),
        deferred=returns.inspect(session,record.clock,frame),path=metadata.path,groups=metadata.groups}
end
