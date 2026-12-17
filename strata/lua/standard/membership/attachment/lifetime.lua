-- Release only bindings captured by the caller. A delayed or nested cleanup
-- must leave a newer attachment of the same member intact.
local a=require("lua.author")
local D=require("lua.standard.definition")

local function release(record,name,dated)
    local item=a.var("dependent")
    local binding=a.var("binding")
    local cutoff=dated and a.arg("at") or a.anchor()
    local valid=a.both(a.negate(a.eq(binding,a.opening())),a.negate(a.earlier(cutoff,binding)))
    local steps={
        a.let("binding",a.invoke(record.binding,item)),
        a.when(valid,{a.invoke(record.detach.action,item)}),
    }
    return D.procedure(name,dated and "members:list at:event" or "members:list",{
        a.each(a.arg("members"),"dependent",{a.when(a.live(item),steps)}),
    })
end

return function(link,record)
    local member=a.arg("member")
    local latest=a.history_by(record.attach.event,link.key,member)
    if record.move then latest=a.latest(latest,a.history_by(record.move.event,link.key,member)) end
    record.binding=link.name..".binding"
    local defs={D.guarded_query(record.binding,"member:ref","event",
        a.invoke(link.name..".isAttached",member),latest,a.opening())}
    if not (link.detach.params and link.detach.params~="") then
        record.release=link.name..".release"
        record.releaseAt=link.name..".releaseAt"
        defs[#defs+1]=release(record,record.release,false)
        defs[#defs+1]=release(record,record.releaseAt,true)
    end
    return {definitions=defs}
end
