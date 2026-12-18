-- Compile authority, response eligibility and the agreed resolution policy.
-- The game owns the participant order and where authority returns.
local a=require("lua.author")
local D=require("lua.standard.definition")
local sequence=require("lua.sequence")
local cycle=require("lua.standard.priority.cycle")
local P={windows=require("lua.standard.priority.windows")}
local compile=require("lua.standard.resolution.plan")
local collections=require("lua.standard.collections")
local busy=a.lt(0,a.queued())

local function append(body,steps)
    for _,step in ipairs(sequence(steps or {},"priority steps")) do body[#body+1]=step end
    return body
end

local function select(p,rule,controller)
    if rule then return rule(controller) end
    return a.invoke(p.successor,controller,p.roster)
end

local function respond(p,spec)
    local nextSeat=select(p,spec.afterDeclaration,a.owner())
    return D.procedure(p.respond,"",{
        a.set(p.scope,p.holder,nextSeat),a.set(p.scope,p.passed,false),
    })
end

local function respond_order(p,spec)
    if not spec.responders then return D.query(p.order,"","list",a.unique(p.participants)) end
    local work=a.var("nextWork")
    local eligible=a.contains(a.var("participants"),a.var("responder"))
    local candidates=a.filter(a.unique(spec.responders(work)),"responder",eligible)
    return {kind="query",name=p.order,params="",result="list",body={
        a.let("participants",a.unique(p.participants)),
        a.let("nextWork",a.invoke(p.nextWork)),
        a.when(a.has_work(work),{a.assign("participants",candidates)}),
        a.finish(a.var("participants")),
    }}
end

local function admission(p,spec)
    if spec.accumulate~=nil then
        local work=a.var("nextWork")
        local allowed=spec.accumulate
        if type(allowed)=="function" then allowed=allowed(work) end
        return {kind="query",name=p.canDeclare,params="",result="bool",body={
            a.let("allowed",a.invoke(p.hasPriority)),
            a.when(a.var("allowed"),{
                a.let("nextWork",a.invoke(p.nextWork)),
                a.when(a.has_work(work),{a.assign("allowed",allowed)}),
            }),
            a.finish(a.var("allowed")),
        }}
    end
    return D.query(p.canDeclare,"","bool",a.invoke(p.hasPriority))
end

local function completion(p,spec)
    local w=spec.windows
    local close=w and append({a.invoke(w.leave)},spec.closed) or {}
    if w and spec.responders then close[#close+1]=a.when(p.active,{a.invoke(p.refresh)}) end
    local resolve,closing=a.var("resolve"),a.var("close")
    return {
        a.let("resolve",w and w.hasWork or busy),a.let("close",w and w.closing or false),
        a.when(resolve,{a.invoke(p.resolve)}),
        a.when(closing,close),
        a.when(a.negate(a.either(resolve,closing)),sequence(spec.advance or {},"priority advance")),
    }
end

local function policyInputs(name,spec)
    assert(not (spec.beat and spec.passBoundary),"choose a beat or an explicit pass boundary")
    local p={
        refresh=name..".refresh",windows=spec.windows,passBoundary=spec.beat and spec.beat.boundary or spec.passBoundary,
        scope=assert(spec.scope or (spec.beat and spec.beat.subject),"missing priority scope"),
        participants=collections.items(assert(spec.participants),"eligible"),roster=a.invoke(name..".order"),
        nextWork=name..".nextWork",canDeclare=name..".canDeclare",order=name..".order",
        holder=spec.holder or name..".holder",passed=spec.passed or name..".passed",
        active=spec.active,window=spec.window,reason=spec.reason or "no priority",
        pass=spec.pass or name..".pass",respond=spec.respond or name..".respond",
        resolve=spec.resolve or name..".resolve",fact=name..".PassRecorded",
        canPass=name..".canPass",hasPriority=name..".hasPriority",successor=name..".next",
    }
    if p.active==nil then p.active=true end
    if spec.beat then
        assert(spec.beat.query and spec.beat.boundary,"expected a clock beat")
        p.active=a.both(p.active,a.negate(a.eq(p.passBoundary,a.opening())))
    end
    if p.window==nil then p.window=spec.windows and a.either(busy,spec.windows.open) or busy end
    if spec.passBoundary~=nil then
        p.window=a.both(p.window,a.negate(a.eq(p.passBoundary,a.opening())))
    end
    return p
end

function P.define(name,spec)
    local p=policyInputs(name,spec)
    local policy=spec.resolution or {}
    p.controllerAt=policy.controllerAt or "settlement"
    assert(p.controllerAt=="settlement" or p.controllerAt=="removal","invalid priority reference")
    assert(policy.publishOnRemoval==nil or type(policy.publishOnRemoval)=="boolean","invalid publication policy")
    p.publishOnRemoval=policy.publishOnRemoval or false
    if p.publishOnRemoval then
        assert(p.controllerAt=="removal" and not policy.tiers,"early priority requires ordered removal")
        assert(not spec.responders or spec.afterResolution,"early priority needs an explicit successor for restricted responders")
    end
    local mode=policy.mode or "one"
    assert(mode=="one" or mode=="all","invalid resolution mode")
    local plan=compile(p.resolve,policy,p.nextWork,p.windows and p.windows.frame)
    local defs=cycle(p,completion(p,spec))
    for _,definition in ipairs(plan.definitions) do defs[#defs+1]=definition end
    defs[#defs+1]=respond_order(p,spec)
    defs[#defs+1]=admission(p,spec)
    defs[#defs+1]=respond(p,spec)
    defs[#defs+1]=require("lua.standard.priority.resolve")(p,spec,plan,mode,select)
    return {
        fields={{p.holder,"ref",assert(spec.first,"missing initial authority")},{p.passed,"bool",false}},
        definitions=defs,
        records={Priority={[name]={holder=p.holder,passed=p.passed,pass=p.pass,respond=p.respond,
            order=p.order,nextWork=p.nextWork,canDeclare=p.canDeclare,mode=mode,scopedPass=p.passBoundary~=nil,
            beat=spec.beat and spec.beat.query,controllerAt=p.controllerAt,publishOnRemoval=p.publishOnRemoval,
            selection=policy.tiers and "ranked" or policy.order or "newest",
            canPass=p.canPass,hasPriority=p.hasPriority,receipt=p.fact,started=policy.started,resolve=p.resolve,refresh=p.refresh}}},
    }
end
return require("lua.authoring.arguments").exports("S.Priority.",P)
