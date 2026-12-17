-- A declared ordered zone determines both attachment order and placement.
-- Hosts can share the same container without reordering a transferred item.
local a=require("lua.author")
local S=require("lua.symbol")
local C=require("lua.standard.collections")
local decision=require("lua.standard.rulebook.decision")
local M={}

function M.define(link,spec,record)
    local zone=spec.zone
    assert(S.is(zone,"Zone") and zone.owner and not zone.grid,"expected an ordered container zone")
    assert(not link.order,"container supplies attachment order")
    assert(spec.transfer==nil or type(spec.transfer)=="boolean","expected a container transfer flag")
    local field=spec.owner
    if field then
        assert(S.is(field,"Field") and field.type=="ref","expected container owner field")
        for _,rule in ipairs(link.follow) do
            assert(field.name~=S.name(rule.from,"Field"),"container owner must remain stable while attached")
        end
    end
    local function owner(host,read)
        if field then return read(host,field) end
        return host
    end
    record.container={zone=zone.name,owner=field and field.name,transfer=spec.transfer}
    link.container={zone=zone,owner=owner,transfer=spec.transfer}
    link.order=function(host,read) return read(owner(host,read),zone) end
end

function M.checks(link,kind,c,op,checks)
    local storage=link.container
    if not storage then return end
    local zone=storage.zone
    local from=storage.owner(a.get(c.member,link.field),a.get)
    if kind~="attach" then
        checks[#checks+1]={"container.source",zone.contains(from,c.member),parameter=link.key}
    end
    if not c.host then return end
    local to=storage.owner(c.host,a.get)
    if kind=="attach" and not storage.transfer then
        decision.include(checks,zone.add:build().requirements,"container",link.key,to,c.member)
        return
    end
    -- A transfer can release a competing claim in its own batch. Inspect the
    -- destination here and let native exclusion validate the completed writes.
    local space=a.lt(a.count(zone.members(to)),zone.capacity)
    if kind=="move" then
        space=a.either(a.eq(from,to),space)
    else
        assert(op.prepare or op.writes,"an attachment transfer needs a source release")
        checks[#checks+1]={"container.free",a.eq(a.count(zone.owners(c.member)),0),parameter=link.key}
    end
    checks[#checks+1]={"container.owner",a.invoke(zone.owner,to),parameter="host"}
    checks[#checks+1]={"container.member",a.invoke(zone.accepts,c.member),parameter=link.key}
    checks[#checks+1]={"container.capacity",space,reason="full attachment container"}
end

function M.write(link,kind,c,writes)
    local storage=link.container
    if not storage then return end
    local zone=storage.zone
    local from=kind~="attach" and storage.owner(c.previous,a.get)
    local to=c.host and storage.owner(c.host,a.get)
    local remove=from and C.remove(from,zone,c.member)
    local add=to and C.add(to,zone,c.member)
    if from and to then
        writes[#writes+1]=a.when(a.negate(a.eq(from,to)),{remove,add})
    else
        writes[#writes+1]=remove or add
    end
end
return M
