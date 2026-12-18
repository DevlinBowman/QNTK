-- Compile a standalone targeted command through the same plan used by
-- larger declaration lifecycles. The caller supplies only policy and effects.
local a=require("lua.author")
local Timing=require("lua.standard.timing")
local Declaration=require("lua.standard.declaration")
local Symbols=require("lua.standard.symbols")
local requirements=require("lua.standard.targets.requirements")
local sequence=require("lua.sequence")

local function timing(policy,requested,checks)
    assert(requested==nil or type(requested)=="boolean","expected queued flag")
    local allowance={checks[1][2]}
    local queued=requested==true or (requested==nil and policy~=nil)
    local continuation
    if policy and policy.canDeclare then
        allowance[2]=policy.canDeclare()
        table.insert(checks,2,{"priority",allowance[2],reason="no priority"})
    end
    if queued and policy then
        continuation={policy.respond and policy.respond() or policy.drain()}
    end
    return Timing.define{activation=Timing.Requested,allowance=allowance,continuation=continuation,
        execution=queued and Timing.Queued or Timing.Immediate,
        interruption=queued and Timing.Open or Timing.Exclusive}
end

return function(graph,action,spec)
    local Targets=require("lua.standard.targets")
    assert(Symbols.is(action,"Action"),"expected a declared action")
    local allowed={targets=true,items=true,accepts=true,defer=true,queued=true,
        apply=true,invalid=true,requires=true,payment=true,costs=true}
    for key in pairs(spec) do assert(allowed[key],"unknown targeted command field "..tostring(key)) end
    local scope=graph:scope(action,{origin=a.controller()})
    assert(not (spec.payment and spec.costs),"choose costs or a payment plan")
    local payment=spec.payment
    if spec.costs then payment=require("lua.standard.payment.costs.bindings").command(scope,spec.costs) end
    for _,target in ipairs(sequence(spec.targets or {},"targets")) do Targets.link(scope,target) end
    local plan=Targets.define{targets=spec.targets,payment=payment,items=spec.items,
        accepts=spec.accepts,defer=spec.defer}
    if action.present then plan.direct=false end
    local name=action.name
    local proc=name..".resolve"
    local defs={}
    local apply=scope:lower(assert(spec.apply,"missing effects"),"apply")
    local invalid=spec.invalid and scope:lower(spec.invalid,"invalid")
    local schema=Timing.operation(proc,{definitions=defs,plan=plan,apply=apply,
        settlement={invalid=invalid},owner=action})
    local checks=requirements.link(scope,spec.requires)
    local profile=timing(graph.settlement,spec.queued,checks)
    local records={}
    local record=Declaration.install(name,{
        definitions=defs,records=records,procedure=proc,profile=profile,plan=plan,
        requires=checks,project=action.present,context={controller=a.actor()},
    })
    local ownership=require("lua.standard.composition.ownership")
    for _,def in ipairs(defs) do
        if not ownership.shared(def) then def.declaration=action end
    end
    record.proc,record.admission=proc,schema.admission
    records.Targets={[action.id]=plan:describe(record)}
    return {definitions=defs,records=records}
end
