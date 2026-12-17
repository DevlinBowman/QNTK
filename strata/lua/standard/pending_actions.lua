-- A pending selection grants authority to the resolving occurrence alone.
-- Keep the cancellation intervention point ahead of every state change.
local sequence=require("lua.sequence")
local S=require("lua.standard.symbols")
local D=require("lua.standard.definition")
local a=require("lua.author")
local target,cause=a.arg("target"),a.work_of(a.anchor())

local function controller(domain)
    return S.executable("Action",domain.name.."Controller",{build=function(self)
        return D.export(D.procedure(self,"target:event",{
            a.require_available(domain.selected(cause,target),"expected selected "..domain.name),
            a.require_available(a.has_work(target),"expected pending "..domain.name),
        },"ref",a.owner_at(target)))
    end})
end

local function transfer(actions,spec)
    local player,before=a.arg("player"),a.var("before")
    local participant=assert(spec.participant,"transfer requires a participant predicate")
    local function build(self)
        return D.asAction(D.procedure(self,"target:event player:ref",{
            a.let("before",actions.controller(target)),
            a.require_available(participant(player),"expected "..participant.name),
            a.require_available(a.negate(a.eq(before,player)),"already controlled"),
            a.handoff_at(target,player),
            a.emit(actions.changed,target,before,player,cause,a.work_handoff(target)),
        }))
    end
    local function call(self,work,recipient,...)
        assert(select("#",...)==0,"unexpected transfer argument")
        return a.invoke(self,work,recipient)
    end
    return S.executable("Action",spec.transfer,{public=true,build=build,call=call})
end

local function cancel(actions,spec)
    local function build(self)
        local checks={a.let("controller",actions.controller(target))}
        local steps={a.cancel_at(target)}
        if spec.dispose then
            for _,step in ipairs(sequence(spec.dispose(target),"disposal steps")) do steps[#steps+1]=step end
        end
        steps[#steps+1]=a.emit(actions.cancelled,target,cause,a.var("controller"),a.work_transition(target))
        return D.asAction(D.proposal(self,"target:event",checks,steps))
    end
    return S.executable("Action",spec.cancel,{public=true,build=build})
end

local function build(self)
    local defs={self.controller:build()}
    if self.transfer then
        defs[#defs+1]=D.fact(self.changed,"work:event before:ref after:ref cause:event handoff:event")
        defs[#defs+1]=self.transfer:build()
    end
    if self.cancel then
        defs[#defs+1]=D.fact(self.cancelled,"target:event cause:event controller:ref frozen:event")
        defs[#defs+1]=self.cancel:build()
    end
    return {definitions=defs}
end

return function(domain,spec)
    assert(S.is(domain,"Pending"),"expected a pending domain")
    local terms={participant=true,transfer=true,changed=true,cancel=true,cancelled=true,dispose=true}
    for key in pairs(spec) do assert(terms[key],"unknown pending intervention "..key) end
    assert(spec.cancel or not (spec.dispose or spec.cancelled),"missing cancellation action")
    assert(spec.transfer or not (spec.participant or spec.changed),"missing transfer action")
    local actions={controller=controller(domain),build=build}
    if spec.transfer then
        actions.changed=spec.changed or domain.name.."ControlChanged"
        actions.transfer=transfer(actions,spec)
    end
    if spec.cancel then
        actions.cancelled=spec.cancelled or domain.name.."Cancelled"
        actions.cancel=cancel(actions,spec)
    end
    return actions
end
