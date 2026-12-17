-- Keep instance provenance addressable after either endpoint disappears.
-- Native history indexes answer identity, direct lineage and work queries.
local a=require("lua.author")
local D=require("lua.standard.definition")
local E={}
local born,ended="Creation.created","Creation.retired"

local function retire()
    local item=a.arg("instance")
    local id=a.var("identity")
    return D.procedure("Creation.retire","instance:ref",{
        a.let("identity",a.id(item)),
        a.let("receipt",a.invoke("Creation.of",id)),
        a.retire(item),
        a.emit(ended,id,a.var("receipt"),a.work_of(a.anchor())),
    })
end

function E.library()
    local item=a.arg("instance")
    return {definitions={
        D.fact(born,"instance:id basis:id origin:id controller:id model:int copy:bool work:event"),
        D.fact(ended,"instance:id receipt:event work:event"),
        D.query("Creation.of","instance:id","event",a.history_by(born,"instance",item)),
        D.query("Creation.end","instance:id","event",a.history_by(ended,"instance",item)),
        D.query("Creation.from","basis:id ordinal:int","event",
            a.history_by(born,"basis",a.arg("basis"),a.arg("ordinal"))),
        D.guarded_query("Creation.byWork","work:event ordinal:int","event",
            a.negate(a.eq(a.arg("work"),a.opening())),
            a.history_by(born,"work",a.arg("work"),a.arg("ordinal")),a.opening()),
        retire(),
    }}
end

function E.publish(c,copy)
    return a.emit(born,a.id(c.instance),a.id(c.basis),c.origin,a.id(c.controller),c.model,copy,a.work_of(a.anchor()))
end

function E.inspect(s,actor,instance)
    local receipt=s:query(actor,"Creation.of",{instance})
    if receipt==0 then return nil end
    local birth=s:inputsAt(receipt,born)
    local ending=s:query(actor,"Creation.end",{instance})
    local result={instance=birth.instance,basis=birth.basis,origin=birth.origin,controller=birth.controller,
        model=birth.model,kind=birth.copy==1 and "copy" or "template",receipt=receipt,
        work=birth.work~=0 and birth.work or nil,
        action=s:context(receipt).action}
    if ending~=0 then
        result.retirement=ending
        local cause=s:inputsAt(ending,ended).work
        if cause~=0 then result.retirementWork=cause end
    end
    return result
end
return E
