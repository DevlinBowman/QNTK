-- Declare activation and execution independently of game vocabulary. Profiles
-- compile to native predicates and detached records shared by all their users.
local a=require("lua.author")
local D=require("lua.standard.definition")
local sequence=require("lua.sequence")
local Symbol=require("lua.symbol")
local T={
    Requested="requested",Event="event",State="state",Proposal="proposal",
    Queued="queued",Immediate="immediate",Maintained="maintained",Transform="transform",
    WhileApplicable="applicable",AffectedController="affected",OncePerProposal="once",
    Open="open",Exclusive="exclusive",ControllerOrder="controller",OwnerOrder="owner",Stable="stable",
}
local terms={continuation=true,activation=true,execution=true,interruption=true,ordering=true,params=true,allowance=true,lifetime=true,repetition=true}
local work={queued=true,immediate=true}
local supported={requested=work,event=work,state={maintained=true},proposal={transform=true}}

local function validate(spec)
    for key in pairs(spec) do assert(terms[key],"unknown timing term "..tostring(key)) end
    local modes=assert(supported[spec.activation],"unknown timing activation")
    assert(modes[spec.execution],"unsupported execution for "..spec.activation)
    if spec.continuation then
        assert(modes==work,"continuation requires scheduled work")
        sequence(spec.continuation,"timing continuation")
    end
    if modes==work then
        local expected=spec.execution==T.Immediate and T.Exclusive or T.Open
        assert(spec.interruption==expected,"expected "..expected.." interruption for "..spec.execution)
    else
        assert(spec.interruption==nil,"interruption requires scheduled work")
    end
    if spec.activation==T.State then
        assert(spec.lifetime==T.WhileApplicable,"expected conditional lifetime")
    else
        assert(spec.lifetime==nil,"lifetime requires maintained execution")
    end
    if spec.activation==T.Proposal then
        assert(spec.repetition==T.OncePerProposal,"expected once per proposal")
    else
        assert(spec.repetition==nil,"repetition requires proposal activation")
    end
    if spec.activation==T.Event then
        assert(spec.ordering==T.ControllerOrder or spec.ordering==T.OwnerOrder or spec.ordering==T.Stable,"missing or unknown event ordering")
    else
        if spec.activation==T.Proposal then
            assert(spec.ordering==T.AffectedController,"expected affected controller")
        else
            assert(spec.ordering==nil,"ordering requires event or proposal activation")
        end
    end
    if spec.activation==T.Requested then
        sequence(spec.allowance,"timing requirements")
        assert(#spec.allowance>0,"declare an explicit allowance")
    else
        assert(not spec.params and not spec.allowance,"only requested timing takes an allowance")
    end
end

function T.define(spec)
    validate(spec)
    local out={}
    for key,value in pairs(spec) do out[key]=value end
    return out
end

function T.allowed(name,...)
    return a.invoke("Timing."..name..".allowed",...)
end

local function require_all(body,key,conditions)
    for _,condition in ipairs(sequence(conditions,"conditions")) do
        body[#body+1]=a.when(a.var(key),{a.assign(key,condition)})
    end
end

local resolution=require("lua.standard.timing.execution.resolution")
T.operation=require("lua.standard.timing.execution.operation")
T.inspectAdmission=resolution.inspectAdmission
T.resolve,T.resolver,T.admission=resolution.resolve,resolution.resolver,resolution.admission

-- Derive contributors on demand from the current membership index.
local function standing(name,profile,spec,byMember)
    validate(profile)
    assert(profile.execution==T.Maintained,"expected maintained timing")
    assert(spec.active~=nil,"missing applicability")
    if byMember then
        local items=require("lua.standard.selection.filter").related(spec.sources,spec.members,spec.applies)
        return D.guarded_query(name,spec.params or "","list",spec.active,items,a.empty())
    end
    local source,item=a.var("timing.source"),a.var("timing.item")
    local applies=a.any(spec.members(source),"timing.item",spec.applies(item,source))
    local contributors=a.filter(spec.sources,"timing.source",applies)
    return D.guarded_query(name,spec.params or "","list",spec.active,contributors,a.empty())
end

function T.sources(name,profile,spec) return standing(name,profile,spec,false) end
function T.members(name,profile,spec) return standing(name,profile,spec,true) end

local replacements=require("lua.standard.timing.replacements")
function T.replacements(name,policy) return replacements.new(T,name,policy) end
T.remaining=replacements.remaining

local arbitrate=require("lua.standard.intervention.replacement")
function T.transform(name,profile,spec)
    validate(profile)
    assert(profile.execution==T.Transform,"expected proposal timing")
    assert(spec.chooser,"missing affected controller")
    return arbitrate(name,spec)
end

local function predicate(name,spec)
    local allowed=a.var("permitted")
    local body={a.let("permitted",a.negate(a.waiting()))}
    require_all(body,"permitted",spec.allowance)
    body[#body+1]=a.finish(allowed)
    return {kind="query",name=name,params=spec.params or "",result="bool",body=body}
end

local capture=require("lua.standard.timing.reactions.capture")
T.lapse,T.capture,T.inspectCapture=capture.lapse,capture.source,capture.inspect
local evidence=require("lua.standard.timing.reactions.evidence")
T.source=evidence.source
T.activation,T.earning,T.inspect=evidence.activation,evidence.earning,evidence.inspect

function T.library(profiles)
    local ownership=require("lua.standard.composition.ownership")
    local records,names={},{}
    local defs=evidence.definitions()
    for _,def in ipairs(capture.definitions()) do defs[#defs+1]=def end
    for _,def in ipairs(defs) do ownership.mark(evidence,def) end
    for name in pairs(profiles) do names[#names+1]=name end
    table.sort(names)
    for _,name in ipairs(names) do
        local spec=profiles[name]
        validate(spec)
        local row={activation=spec.activation,execution=spec.execution,
            interruption=spec.interruption,ordering=spec.ordering,lifetime=spec.lifetime,repetition=spec.repetition}
        if spec.activation==T.Requested then
            row.query="Timing."..name..".allowed"
            defs[#defs+1]=ownership.mark(spec,predicate(row.query,spec))
        end
        records[name]=ownership.mark(spec,row)
    end
    return {definitions=defs,records={Timing=records}}
end

local copies=require("lua.standard.timing.pending.copies")
function T.copies(name,policy) return copies.new(T,name,policy) end

T.transfer=require("lua.standard.timing.pending.transfer")
local admit=require("lua.standard.timing.execution.admission")
function T.admit(profile,spec)
    validate(profile)
    assert(work[profile.execution],"timing does not admit pending work")
    return admit(profile,spec)
end

-- Simple requests share the catalog predicate with projection. More complex
-- declarations may check T.allowed before paying and call T.admit afterwards.
function T.request(name,profiles,key,work)
    local profile=assert(profiles[key],"unknown timing profile")
    assert(profile.activation==T.Requested,"expected requested timing")
    local args={}
    for _,param in ipairs(D.parameters(profile.params)) do args[#args+1]=a.arg(param) end
    return D.command(name,profile.params or "",{
        a.guard(T.allowed(key,unpack(args)),"timing unavailable"),
        T.admit(profile,work),
    })
end
T.channel=require("lua.standard.timing.reactions.channel")
local events=require("lua.standard.timing.reactions.events")
function T.events(name,book,spec)
    local ordered,seen,later={},{},{}
    for _,channel in ipairs(sequence(spec.channels,"timing channels")) do
        local profile=channel.profile
        validate(profile)
        assert(profile.activation==T.Event,"expected event timing")
        local fact=channel.fact and Symbol.name(channel.fact,"Fact")
        assert(fact and not seen[fact],"missing or duplicate capture fact")
        seen[fact]=true
        assert(channel.admission==nil or type(channel.admission)=="boolean","invalid admission tracking")
        assert(type(channel.deliver)=="function","missing capture delivery")
        for _,listener in ipairs(sequence(channel.listeners,"timing listeners")) do
            assert(type(listener.arguments)=="function","missing capture arguments")
            for _,key in ipairs({"before","after","capture","order","link"}) do
                assert(listener[key]==nil,"unsupported timing listener term "..key)
            end
        end
        local group=profile.execution==T.Immediate and ordered or later
        group[#group+1]=channel
    end
    for _,channel in ipairs(later) do ordered[#ordered+1]=channel end
    assert(#ordered>0,"missing timing channels")
    return events(name,book,spec,ordered)
end
local scheduler=require("lua.standard.timing.reactions.scheduler")
function T.scheduler(name,spec) return scheduler(T,name,spec) end

function T.resolving(session)
    local work=session:resolving()
    if work and not work.selecting and not session:has_record("TimingOrder",work.prompt) then return work end
end
return require("lua.authoring.arguments").exports("S.Timing.",T)
