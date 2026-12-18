-- A planned operation has one argument layout, execution gate and admission
-- query. Only the chosen effect and its settlement policy vary between games.
local D=require("lua.standard.definition")
local resolution=require("lua.standard.timing.execution.resolution")

local function ownedEffect(name,spec,signature)
    local effect=spec.effect and spec.effect(signature) or D.procedure(name..".apply",signature,spec.apply)
    assert(effect.params==signature,"incompatible effect signature for "..name)
    if effect.declaration or not spec.owner then return effect end
    local instance={declaration=spec.owner}
    for key,value in pairs(effect) do instance[key]=value end
    return instance
end

local function execution(name,spec,effect,args,params)
    local edits=spec.program
    if edits then
        return edits.library.attach(edits.key,name,edits.slot,effect,{
            base=args,work=params,active=edits.active,
        })
    end
    return {effect=effect.kind=="ability" and effect.name or nil,apply={D.invoker(effect)(unpack(args))}}
end

return function(name,spec)
    local plan=assert(spec.plan,"missing target plan")
    local signature,args,params=plan:resolution()
    assert((spec.effect~=nil)~=(spec.apply~=nil),"expected one effect or operation body")
    local effect=ownedEffect(name,spec,signature)
    local run=execution(name,spec,effect,args,params)
    local policy=spec.settlement or {}
    local proc,preview=resolution.resolver(name,params,{
        plan=plan,admission=policy.admission,before=policy.before,apply=run.apply,after=policy.after,
        invalid=policy.invalid,cleanup=policy.cleanup,
        effect=run.effect,completed=run.completed,failed=policy.failed,
    })
    if spec.scope then proc=D.scope(proc,spec.scope) end
    proc.declaration=spec.owner
    local definitions=spec.definitions
    table.insert(spec.effects or definitions,effect)
    table.insert(definitions,proc)
    table.insert(definitions,preview)
    local record=plan:describe(spec.record or {})
    record.admission=preview.name
    return record
end
