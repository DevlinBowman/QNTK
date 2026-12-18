-- Coordinate requested work across payment, survival, targeting and handoff.
-- The rulebook supplies the conditions and consequences of each boundary.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local T=require("lua.standard.timing")
local E=require("lua.standard.declaration.evidence")
local sequence=require("lua.sequence")
local M={library=E.library,inspect=E.inspect,outcome=E.outcome}
M.members=require("lua.standard.declaration.members")
local methods=require("lua.standard.declaration.methods")
M.linkCosts,M.publish=methods.link,methods.publish
local terms={source=true,origin=true,payment=true,represent=true,settle=true,viable=true,
    prepare=true,work=true,admitted=true,stopped=true,cancelled=true,withdrawn=true}
local requestTerms={profiles=true,timing=true,timingArgs=true,params=true,requires=true}
local context={
    request=a.var("declaration.request"),
    actor=a.var("declaration.actor"),source=a.var("declaration.source"),
    origin=a.var("declaration.origin"),payment=a.var("declaration.payment"),
    commitment=a.var("declaration.commitment"),
}

local function append(body,steps)
    for _,step in ipairs(sequence(steps or {},"declaration steps")) do body[#body+1]=step end
end

local function finish(spec,outcome,work)
    local terminal=a.emit("Declaration.finished",context.commitment,work or a.opening(),E[outcome])
    local steps={terminal}
    if spec[outcome] then
        local actions=spec[outcome](context,work)
        if outcome=="admitted" then
            steps[#steps+1]=a.when(a.matching_at(work,spec.work.proc),actions)
        else
            append(steps,actions)
        end
    end
    return steps
end

local function admission(spec)
    local work={}
    for key,value in pairs(spec.work) do
        assert(key~="work" and key~="activation" and key~="earning","declaration requires fresh requested work")
        assert(key~="committed" and key~="cancelled" and key~="withdrawn" and key~="represented",
            "use declaration callbacks for "..key)
        work[key]=value
    end
    if type(work.args)=="function" then
        work.args=sequence(work.args(context),"declaration work arguments")
    end
    work.represented=function(item)
        return {a.emit("Declaration.pushed",context.commitment,item)}
    end
    work.committed=function(item) return finish(spec,"admitted",item) end
    work.cancelled=function(item) return finish(spec,"cancelled",item) end
    work.withdrawn=function(item) return finish(spec,"withdrawn",item) end
    return T.admit(spec.profile,work)
end

local function payment(spec)
    local steps={
        a.let("declaration.request",a.packet_anchor()),
        a.let("declaration.actor",a.id(a.actor())),
        a.let("declaration.source",a.id(assert(spec.source))),
        a.let("declaration.origin",a.id(spec.origin or spec.source)),
        a.let("declaration.payment",a.opening()),
    }
    if spec.payment then
        assert(spec.payment.capture,"expected a payment plan with a receipt")
        local pay=spec.payment.capture("declaration.payment",context.request)
        if spec.paymentWhen~=nil then pay={a.when(spec.paymentWhen,pay)} end
        append(steps,pay)
    end
    append(steps,spec.represent)
    local c=context
    steps[#steps+1]=a.let("declaration.commitment",
        a.publish("Declaration.committed",c.request,c.actor,c.source,c.origin,c.payment))
    return steps
end

-- For split routes, the caller has already run the complete admission checks.
-- Freeze the continuation decision so a later effect cannot also run failure.
function M.commit(spec)
    assert(spec.profile.activation==T.Requested,"expected requested timing")
    for key in pairs(spec) do
        assert(terms[key] or key=="profile" or key=="paymentWhen","unknown commitment term "..tostring(key))
    end
    local steps=payment(spec)
    append(steps,spec.settle)
    local viable=spec.viable
    if type(viable)=="function" then
        viable=viable(context)
        assert(viable~=nil,"missing continuation")
    end
    if viable==nil then viable=true end
    steps[#steps+1]=a.let("declaration.viable",viable)
    local ready={}
    append(ready,spec.prepare)
    ready[#ready+1]=admission(spec)
    steps[#steps+1]=a.when(a.var("declaration.viable"),ready)
    steps[#steps+1]=a.when(a.negate(a.var("declaration.viable")),finish(spec,"stopped"))
    return {a.undertake(steps)}
end

local function requested(request)
    local payment=request.payment
    return M.commit{
        profile=request.profile,source=payment and payment.source or a.actor(),payment=payment,
        work={proc=request.proc,controller=a.actor(),plan=request.plan,slots=request.slots,intent=request.intent},
    }
end

function M.install(name,spec)
    assert(not spec.request or spec.commit,"a custom request requires a commitment policy")
    return methods.install(name,spec,spec.commit or requested)
end

-- The command and the host legality query share the action's exact checks.
function M.route(name,spec)
    local args={}
    for _,key in ipairs(D.parameters(spec.params)) do args[#args+1]=a.arg(key) end
    local action=R.action(name,{params=spec.params,public=false,requires=spec.requires,
        apply=spec.apply,declaration=spec.declaration})
    local command=D.command(name..".play",spec.params or "",{a.invoke(name,unpack(args))})
    action.definitions[#action.definitions+1]=command
    return action
end

function M.define(name,spec)
    local profile=assert(spec.profiles[spec.timing],"unknown timing profile")
    local checks={}
    append(checks,spec.requires)
    local args=sequence(spec.timingArgs or {},"timing arguments")
    checks[#checks+1]={"timing",T.allowed(spec.timing,unpack(args)),reason="timing unavailable"}
    if spec.payment then append(checks,spec.payment.requires) end
    local request={profile=profile}
    for key,value in pairs(spec) do
        assert(requestTerms[key] or terms[key],"unknown declaration term "..tostring(key))
        if terms[key] then request[key]=value end
    end
    local route=M.route(name,{params=spec.params,requires=checks,apply=M.commit(request),
        declaration=spec.payment and spec.payment.declaration})
    route.records={Declaration={[name]={procedure=spec.work.proc,timing=spec.timing,
        command=name..".play",allowed=name..".allowed"}}}
    return D.compose(route,E.library(),T.library({[spec.timing]=profile}))
end
return require("lua.authoring.arguments").exports("S.Declaration.",M)
