-- Compile one read-only branch decision and commit it under the clock's lock.
-- A suspended transition retains its chosen edge even if a predicate changes.
local a=require("lua.author")
local D=require("lua.standard.definition")
local sequence=require("lua.sequence")
local plan=require("lua.standard.time.clock.plan")
local returns=require("lua.standard.time.clock.returns")
local C={}

local function decision(name,stage,branches)
    local choice=a.var("clock.branch")
    local body={a.let("clock.branch",0)}
    local active=a.invoke(name..".is."..stage)
    local cases={}
    for index,branch in ipairs(branches) do
        local claim={a.assign("clock.branch",index)}
        if branch.when~=nil then claim={a.when(branch.when,claim)} end
        if branch.resume then claim={a.when(a.invoke(name..".canResume"),claim)} end
        cases[index]=a.when(a.eq(choice,0),claim)
    end
    body[#body+1]=a.when(active,cases)
    body[#body+1]=a.finish(choice)
    return {kind="query",name=name..".choose."..stage,params="",result="int",body=body}
end

local function commit(clock,stage,branch,i,layout,cause)
    local name=clock.name
    local apply={a.let("clock.cause",cause and a.invoke(cause) or a.opening())}
    local code,enter,frame=returns.select(clock,layout,branch,apply)
    apply[#apply+1]=a.emit(name..".chosen",a.invoke(name..".boundary"),stage.code,i,code,a.var("clock.cause"),frame)
    for _,step in ipairs(stage.plan.common) do apply[#apply+1]=step end
    for _,step in ipairs(sequence(branch.before or {},"transition steps")) do apply[#apply+1]=step end
    apply[#apply+1]=a.set(clock.subject,name..".transitioning",false)
    apply[#apply+1]=enter
    return apply
end

-- Project the effective destination, including a deferred return. The branch
-- query remains the sole owner of eligibility and precedence.
local function destination(name,stage,row,layout)
    local index=a.var("clock.branch")
    local select={a.let("clock.branch",a.invoke(row.choose))}
    for i,branch in ipairs(stage.plan.branches) do
        local code
        if branch.resume then
            code=a.event_arg(name..".deferred",a.invoke(name..".returnFrame"),"destination")
        else code=layout.index[branch.to].code end
        select[#select+1]=a.when(a.eq(index,i),{a.assign("clock.destination",code)})
    end
    return {kind="query",name=row.destination,params="fallback:int",result="int",body={
        a.let("clock.destination",a.arg("fallback")),
        a.when(a.negate(a.invoke(name..".transitioning")),select),
        a.finish(a.var("clock.destination")),
    }}
end

local function compile(clock,stage,row,layout,defs)
    local name=clock.name
    local procedure=name..".continue."..stage.name
    local preview=decision(name,stage.name,stage.plan.branches)
    defs[#defs+1]=preview
    row.choose,row.destinations,row.branches=preview.name,{},{}
    row.destination=name..".destination."..stage.name
    defs[#defs+1]=destination(name,stage,row,layout)
    local index=a.var("clock.chosen")
    local lock=name..".transitioning"
    local body={
        a.guard(a.negate(a.get(clock.subject,lock)),"clock transition in progress"),
        a.let("clock.chosen",a.invoke(preview.name)),
        a.guard(a.lt(0,index),"inactive clock continuation"),
        a.set(clock.subject,lock,true),
    }
    for i,branch in ipairs(stage.plan.branches) do
        row.destinations[i]=branch.to or false
        local cause
        if branch.cause~=nil then
            cause=name..".cause."..stage.name.."."..i
            defs[#defs+1]=D.query(cause,"","event",branch.cause)
        end
        row.branches[i]={to=branch.to,label=branch.label,defer=branch.defer,resume=branch.resume,cause=cause}
        body[#body+1]=a.when(a.eq(index,i),commit(clock,stage,branch,i,layout,cause))
    end
    defs[#defs+1]=D.procedure(procedure,"",body)
    row[stage.plan.policy]=procedure
end

function C.install(clock,layout,rows,defs,routes,fields)
    local name=clock.name
    local fact=name..".chosen"
    defs[#defs+1]=D.fact(fact,"boundary:event source:int branch:int destination:int cause:event frame:event")
    defs[#defs+1]=D.query(name..".choice","boundary:event","event",a.history_by(fact,"boundary",a.arg("boundary")))
    plan.build(layout)
    returns.install(clock,layout,defs,routes,fields)
    for _,stage in ipairs(layout.stages) do
        local row=rows[stage.name]
        if next(layout.exits) then row.returnFrame=name..".returnFrame" end
        if stage.plan then compile(clock,stage,row,layout,defs) end
    end
end

-- Inspect the same decision used by the command without acquiring authority
-- to release it. Once a transition starts, only its committed receipt applies.
function C.preview(session,actor,name)
    if session:query(actor,name..".transitioning",{})==1 then return end
    local code=session:query(actor,name..".stage",{})
    local source=session:record(name..".index",tostring(code)).name
    local row=session:record(name,source)
    if not row.choose then return end
    local index=session:query(actor,row.choose,{})
    local branch=row.branches[index]
    if not branch then return end
    local result={boundary=session:query(actor,name..".boundary",{}),from=source,branch=index,
        label=branch.label,to=branch.to,defer=branch.defer}
    if branch.cause then
        local cause=session:query(actor,branch.cause,{})
        if cause~=0 then result.cause=cause end
    end
    if branch.resume then
        local frame=returns.inspect(session,name,session:query(actor,row.returnFrame,{}))
        result.resumed,result.to=frame.event,frame.to
    end
    return result
end

-- Read a published visit even when its clock uses a custom signal prefix.
-- The destination record distinguishes this visit from another clock's.
function C.transition(session,name,event)
    local edge,signal=session:inputsAt(event)
    assert(edge.from and edge.to and edge.previous,"expected clock boundary")
    local function stage(code) return session:record(name..".index",tostring(code)).name end
    local to=stage(edge.to)
    assert(session:record(name,to).signal==signal,"wrong clock boundary")
    return {event=event,kind=signal,previous=edge.previous,from=stage(edge.from),to=to}
end

function C.inspect(session,actor,name,boundary)
    local event=session:query(actor,name..".choice",{boundary})
    if event==0 then return nil end
    local choice=session:inputsAt(event,name..".chosen")
    local function stage(code) return session:record(name..".index",tostring(code)).name end
    local source=stage(choice.source)
    local branch=session:record(name,source).branches[choice.branch]
    local result={event=event,boundary=choice.boundary,from=source,branch=choice.branch,
        to=stage(choice.destination),label=branch.label}
    if choice.cause~=0 then result.cause=choice.cause end
    if branch.defer then result.deferred=returns.inspect(session,name,choice.frame) end
    if branch.resume then result.resumed=choice.frame end
    return result
end
return require("lua.authoring.arguments").exports("S.Time.",C)
