-- Explore actual commands and continuations on isolated branches. Only the host can certify that
-- it has supplied all actors, commands and external ways for its game to make progress.
local positions=require("lua.analysis.positions")
local progress=require("lua.progress")
local sequence=require("lua.sequence")

local function limit(n,minimum)
    assert(type(n)=="number" and n>=minimum and n<math.huge and n%1==0,"invalid exploration limit")
    return n
end

local function inspect(s,model)
    s.observing=true
    local spec=model(s)
    s.observing=nil
    assert(type(spec.terminal)=="boolean","declare whether this state is terminal")
    return spec
end

local function path(node,input)
    local result={}
    while node.input do
        result[node.depth]=node.input
        node=node.parent
    end
    if input then result[#result+1]=input end
    return result
end

local function finding(ctx,node,report,input)
    local item={report=report,path=path(node,input)}
    ctx.result.findings[#ctx.result.findings+1]=item
    if ctx.report then ctx.report(item) end
end

local function execute(s,input,request)
    if input.command then return s:submit(input.actor,input.command,input.args) end
    if input.decline then return s:decline(input.actor,request) end
    return s:answer(input.actor,request,input.answer)
end

local function enqueue(ctx,node,input,branch)
    local key=positions.key(branch,ctx.identify)
    if key and ctx.visited[key] then
        positions.link(ctx.visited[key],node)
        return
    end
    if node.depth>=ctx.depth or ctx.last>=ctx.states then
        ctx.result.truncated=true
        return
    end
    ctx.last=ctx.last+1
    local child={s=branch,input=input,parent=node,depth=node.depth+1}
    ctx.queue[ctx.last]=child
    if key then ctx.visited[key]=child end
    positions.link(child,node)
end

local function attempt(ctx,node,input,request)
    local result=ctx.result
    if result.attempts>=ctx.inputs then
        result.truncated=true
        node.partial=true
        return false
    end
    result.attempts=result.attempts+1
    local branch=node.s:fork()
    local value,reason,signal=execute(branch,input,request)
    if value~=nil or (signal and signal.committed) then
        node.viable=node.viable+1
        enqueue(ctx,node,input,branch)
    elseif not signal then
        node.partial=true
        finding(ctx,node,branch:diagnostic() or {code="explore.invalid",message=reason},input)
    else
        node.cause=node.cause or branch:diagnostic()
    end
    return true
end

local function answers(ctx,node,actor,q)
    if q.requirement=="may" and not attempt(ctx,node,{actor=actor,decline=true},q) then return end
    local first,last=q.min,q.max
    if q.choices then first,last=1,#q.choices end
    for i=first,last do
        local value=q.choices and q.choices[i] or i
        if not attempt(ctx,node,{actor=actor,answer=value},q) then return end
    end
end

local function commands(ctx,node,spec)
    for _,row in ipairs(sequence(spec.commands or {},"exploration commands")) do
        local args=sequence(row.args or {},"command arguments")
        local input={actor=assert(row.actor),command=assert(row.command),args={}}
        for i,v in ipairs(args) do input.args[i]=v end
        if not attempt(ctx,node,input) then return end
    end
end

local function examine(ctx,node,model)
    local s=node.s
    local spec=inspect(s,model)
    node.terminal,node.revision=spec.terminal,s:revision()
    if spec.terminal then return end
    for _,name in ipairs({"automatic","wakeups"}) do
        if spec[name]~=nil and limit(spec[name],0)>0 then ctx.result.external=true end
    end
    local chooser=s:pending_actor()
    local q=chooser and s:pending(chooser)
    local known=not chooser
    for _,actor in ipairs(sequence(spec.actors,"exploration actors")) do
        if actor==chooser then known=true end
    end
    node.viable=0
    if q then answers(ctx,node,chooser,q) end
    commands(ctx,node,spec)
    local complete=known and spec.complete==true and not node.partial and #spec.actors>0
        and spec.automatic~=nil and spec.wakeups~=nil
    if not complete then ctx.result.incomplete=true end
    local report=progress.assess(s,{terminal=false,revision=s:revision(),viable=node.viable,
        automatic=spec.automatic or 0,wakeups=spec.wakeups or 0,complete=complete,allActors=complete,
        chooser=chooser,request=q and q.id,mandatory=q and q.requirement=="must"})
    if report then
        report.cause=node.cause
        finding(ctx,node,report)
    end
end

return function(session,model,limits)
    local result={states=0,attempts=0,findings={},truncated=false,incomplete=false}
    local ctx={queue={{s=session:fork(),depth=0}},last=1,result=result,report=limits.onFinding,
        depth=limit(limits.depth or 4,0),states=limit(limits.states or 128,1),inputs=limit(limits.inputs or 1024,1)}
    ctx.identify,ctx.requireTerminal,ctx.visited=limits.key,limits.requireTerminal,{}
    local first=positions.key(ctx.queue[1].s,ctx.identify)
    if first then ctx.visited[first]=ctx.queue[1] end
    while result.states<ctx.last do
        result.states=result.states+1
        local node=ctx.queue[result.states]
        examine(ctx,node,model)
        node.s=nil
    end
    positions.verify(ctx,finding)
    return result
end
