-- Resolve trusted game projections from stable events. Only this adapter needs physical journal positions
-- or collection handles. Named arguments come from the admitted operation signature.
local applicationSource=require("lua.symbol.application")
local symbol=require("lua.symbol")
local sequence=require("lua.sequence")
local result=require("lua.query_result")

local function evidence(session,event,expected)
    local row=session:entry(session:position(event))
    assert(row.kind~="identity","event payload expired")
    if expected~=nil then
        local name=session.signatures:program(expected)
        assert(session.signatures:hasInputs(row) and row.name==name,"unexpected input source "..row.name)
    end
    return row
end

local function field(session,position,id,key)
    local name=symbol.name(key,"Field")
    assert(not name:find("%z"),"invalid field name")
    local value=session:get(id,name,position)
    if result.collection(session:projection_kind(name)) then value=session:items(value) end
    return value,name
end

-- Explain one execution from its own opening. A call can have passed admission
-- and still be waiting or vetoed. Only a finish supplies a return value.
local function ancestry(session,item)
    local context=session:context(item.event)
    local trace={event=item.event,occurrence=item,context=context,work=context.work,packet=context.packet,calls={}}
    local current=item
    while current do
        if current.kind=="begin" or current.kind=="fact" then
            trace.calls[#trace.calls+1]=current
            if current.kind=="begin" and (not trace.operation or current.event==context.action) then
                trace.operation=current
            end
            if current.event==context.chain or current.scope=="interrupt" then break end
        elseif current.kind=="attempt" and not trace.attempt then
            trace.attempt=current
        end
        local parent=current.parent
        while parent do
            local row=session:entry(session:position(parent))
            if row.kind~="identity" then break end
            trace.expired=true
            parent=row.parent~=0 and session:event(row.parent) or nil
        end
        current=parent and session:occurrence(parent)
    end
    return trace
end

local effects={write=true,create=true,remove=true,fact=true,enqueue=true,copy=true,resolve=true,
    cancel=true,withdraw=true,handoff=true,retarget=true,denied=true}

-- The context owns action and chain boundaries. For unscoped callers,
-- an interrupt can also have zero for both, so check its parent path.
local function belongs(session,context,root,event)
    local owner=session:context(event)
    if owner.action~=context.action or owner.chain~=context.chain then return false end
    if owner.action~=0 or owner.chain~=0 then return true end
    local pos=session:position(event)
    while pos>root do
        local row=session:entry(pos)
        if row.kind=="begin" and row.member=="interrupt" then return false end
        pos=row.parent
    end
    return pos==root
end

local function explain(session,event,expected)
    local trace=session:ancestry(event,expected)
    trace.effects,trace.amendments={},{}
    -- A failed after rule leaves the earlier body completion intact.
    if trace.occurrence.kind=="unavailable" then trace.failure=trace.occurrence end
    if trace.occurrence.kind=="denied" or trace.occurrence.kind=="attempt" then
        -- An atomic attempt either retains its invocation or just the denial.
        -- The enclosing command's successful return belongs to neither.
        local pos=session:position(trace.attempt.event)
        local child=session:occurrence(session:event(pos+1))
        assert(child.parent==trace.attempt.event,"invalid attempt evidence")
        if child.kind=="denied" then
            trace.operation,trace.failure=trace.attempt,child
            return trace
        end
        assert(child.kind=="begin","invalid attempt evidence")
        trace.operation=child
    end
    local call=trace.operation
    if not call then return trace end
    local root=session:position(call.event)
    local context=session:context(call.event)
    for position=root+1,session:size() do
        local row=session:entry(position)
        if row.parent==root and row.kind=="finish" then
            trace.completion=session:occurrence(session:event(position))
            break
        elseif row.parent==root and row.kind=="admitted" then
            trace.admission=session:occurrence(session:event(position))
        elseif row.kind=="amend" and session:entry(row.parent).parent==root then
            trace.amendments[#trace.amendments+1]=session:occurrence(session:event(position))
        elseif row.kind=="veto" or row.kind=="unavailable" then
            -- The failure references the outermost invocation that was unwound.
            if row.reference<=root then
                trace.failure=session:occurrence(session:event(position))
                break
            end
        elseif effects[row.kind] and belongs(session,context,root,session:event(position)) then
            trace.effects[#trace.effects+1]=session:occurrence(session:event(position))
        end
    end
    return trace
end

-- Resolve both grouped outputs and linked calls against the same frozen
-- application. A packet is transparent to the caller-local operand index.
local function application(session,row,symbol)
    if row.kind=="packet" then
        local owner=session.signatures.symbols[row.name]
        if owner then return applicationSource.at(session:record("Symbol",owner),row.member) end
        return
    end
    if not symbol or row.parent==0 then return end
    if row.kind=="finish" then row=session:entry(row.parent) end
    if (row.kind~="begin" and row.kind~="fact" and row.kind~="enqueue") or row.before==0 or row.parent==0 then return end
    local parent=session:entry(row.parent)
    if parent.kind=="publication" and parent.parent~=0 then parent=session:entry(parent.parent) end
    while parent.kind=="packet" do parent=session:entry(parent.parent) end
    if parent.kind~="begin" then return end
    local owner=session.signatures.symbols[parent.name]
    if not owner then return end
    local node=session:record("Symbol",owner)
    return applicationSource.edge(node,row.before,symbol)
end

local function occurrence(self,event,expected)
    local row=evidence(self,event,expected)
    local item={event=event,kind=row.kind,name=row.name,actor=row.actor,revision=row.revision}
    if row.parent~=0 then item.parent=self:event(row.parent) end
    if row.reference~=0 then item.reference=self:event(row.reference) end
    if self.signatures:hasInputs(row) then
        item.program = self.signatures:reference(row.name)
        item.inputs, item.symbol, item.result = self:inputs(row, "occurrence")
    end
    item.application=application(self,row,item.symbol)
    if row.kind=="begin" and row.member~="" then item.scope=row.member end
    if row.kind=="write" or row.kind=="create" or row.kind=="remove" then item.subject=row.subject end
    if row.kind=="amend" or row.kind=="retarget" then item.parameter=row.member end
    if row.kind=="write" or item.parameter then item.before,item.after=self.signatures:change(self,row) end
    if row.kind=="denied" or row.kind=="veto" or row.kind=="unavailable" then item.reason=row.member end
    if row.kind=="veto" then item.source=row.subject end
    if row.kind=="handoff" then item.before,item.after=row.args[1],row.args[2] end
    if row.kind=="answer" then item.value=row.args[1] end
    if row.kind=="answer" or row.kind=="decline" then item.forced=row.member=="forced" end
    if row.kind=="resolve" or row.kind=="cancel" or row.kind=="withdraw" then item.depth=row.before end
    return item
end

-- Walk retained openings from the direct owner outward. The engine
-- resolves each hop, including deferred work. A copy has its own identity.
local function packetPath(self,event)
    local path={}
    while event and event~=0 do
        if self:entry(self:position(event)).kind=="identity" then return path,"expired" end
        local opening=self:packet_of(event)
        if opening==0 then break end
        local item=self:occurrence(opening)
        path[#path+1]=item
        if item.kind=="copy" then break end
        event=item.parent
    end
    return path
end

return function(Session)
    Session.occurrence=occurrence
    Session.packet_path=packetPath
    Session.explain=explain

    function Session:ancestry(event,expected)
        return ancestry(self,self:occurrence(event,expected))
    end

    -- Keep the original handle-valued contract for low-level clients.
    function Session:inputsAt(event,expected)
        local row=evidence(self,event,expected)
        local inputs,id=self:inputs(row,true)
        return inputs,row.name,id
    end

    -- The existing tail merge reads one handle, regardless of the total history length.
    function Session:latest(name,through)
        local events,count=self:recent({name},1,through)
        if count==0 then return nil,0 end
        return self:occurrence(events[1]),count
    end

    function Session:at(event,id,fields)
        local position=event==nil and self:size() or self:position(event)
        if type(fields)=="string" or symbol.is(fields) then return (field(self,position,id,fields)) end
        local values={}
        for _,key in ipairs(sequence(fields,"fields")) do
            local value,name=field(self,position,id,key)
            values[name]=value
        end
        return values
    end
end
