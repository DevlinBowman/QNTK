-- Deal a prefix from one owned list to several owners of a destination list.
-- Each delivery uses the ordinary transfer checks and paired observations.
local a=require("lua.author")
local Symbol=require("lua.symbol")
local D=require("lua.standard.definition")
local operations=require("lua.standard.membership.operations")
local distribution=require("lua.standard.collections.distribution")

return function(reference,spec)
    local name=Symbol.name(reference,"Action")
    local source=assert(spec.source,"missing deal source")
    local target=assert(spec.destination,"missing deal destination")
    assert(not source.grid and not target.grid,"deal requires list zones")
    local field,to=operations.storage(source),operations.storage(target)
    assert(source.name~=target.name and field~=to,"deal requires distinct zones")
    local from=a.arg("from")
    local transfer=name..".transfer"
    local move=operations.transfer(transfer,source,target)
    local plan=distribution.define(reference,{
        params="from:ref",recipients=spec.recipients,items=a.get(from,field),
        order=spec.order,perRecipient=spec.perRecipient,requires=spec.requires,public=spec.public,
        accepts=function(owner,n)
            return a.negate(a.lt(target.capacity,a.add(a.count(a.get(owner,to)),n)))
        end,
        canAssign=function(owner,item) return move.allowed(from,owner,item) end,
        apply=function(owner,item) return {move.invoke(from,owner,item)} end,
    })
    local record=plan.records.Distribution[name]
    record.source,record.destination,record.transfer=source.name,target.name,transfer
    local library=D.compose(plan,move)
    library.allowed,library.distribute=plan.allowed,plan.distribute
    library.assigned,library.completed=plan.assigned,plan.completed
    return library
end
