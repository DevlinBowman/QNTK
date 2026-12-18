-- Compile admission, detachment and transfer from the same constraints and the same ordered fields.
local a=require("lua.author")
local C=require("lua.standard.collections")
local R=require("lua.standard.rulebook")
local Symbol=require("lua.symbol")
local placement=require("lua.standard.membership.placement")
local M={}
local member=a.arg("member")

-- Keep a symbolic field intact until catalog indexing. Shared grid zones
-- track presence per occupant and have no ordered list on an owner.
local function storage(zone)
    if Symbol.is(zone) then
        assert(Symbol.is(zone,"Zone") and zone.owner and zone.entered and zone.left,"expected an owned zone")
        return zone
    end
    assert(zone.field and zone.entered and zone.left,"expected a zone or relationship")
    return zone.field
end
M.storage=storage

local function present(zone,owner)
    return a.invoke(zone.contains or zone.name..".contains",owner,member)
end

local function admission(zone,key,source)
    local owner=a.arg(key)
    local checks={}
    if zone.owner then checks[#checks+1]={"owner",concept=zone.owner,parameter=key} end
    if zone.accepts then checks[#checks+1]={"member",concept=zone.accepts,parameter="member"} end
    checks[#checks+1]={"duplicate",a.negate(present(zone,owner)),parameter="member"}
    if zone.exclusive and (not source or source.exclusive~=zone.exclusive) then
        checks[#checks+1]={"available",a.negate(a.assigned(storage(zone),member)),parameter="member"}
    end
    local count=a.count(a.get(owner,storage(zone)))
    checks[#checks+1]={"capacity",a.lt(count,zone.capacity),parameter=key}
    if zone.grid then placement.checks(zone,owner,checks) end
    return checks
end

local function changes(source,zone,from,to)
    local writes={}
    if source then
        writes[#writes+1]=C.remove(from,storage(source),member)
        if source.slot and (not zone or source.slot~=zone.slot) then
            writes[#writes+1]=a.set(member,source.slot,0)
        end
    end
    if zone then
        writes[#writes+1]=C.add(to,storage(zone),member)
        if zone.slot then writes[#writes+1]=a.set(member,zone.slot,placement.cell(zone)) end
    end
    return a.batch(writes)
end

local function parameters(base,zone)
    return base..(zone.grid and " x:int y:int" or "")
end

function M.install(zone,action)
    local owner=a.arg("owner")
    local params="owner:ref member:ref"
    action(zone.add,parameters(params,zone),admission(zone,"owner"),{
        changes(nil,zone,nil,owner),a.emit(zone.entered,owner,member),
    })
    action(zone.remove,params,{{"membership",present(zone,owner),parameter="member"}},{
        changes(zone,nil,owner),a.emit(zone.left,owner,member),
    })
end

function M.transfer(name,source,destination,spec)
    spec=spec or {}
    local from,to=a.arg("from"),a.arg("to")
    local checks=admission(destination,"to",source)
    table.insert(checks,1,{"source",present(source,from),parameter="member"})
    local extra=spec.requires or {}
    for i=#extra,1,-1 do table.insert(checks,1,extra[i]) end
    return R.action(name,{
        params=parameters("from:ref to:ref member:ref",destination),public=spec.public,privateByDefault=true,
        requires=checks,apply={
            changes(source,destination,from,to),
            a.together({a.emit(source.left,from,member),a.emit(destination.entered,to,member)}),
        },
    })
end
return require("lua.authoring.arguments").exports("S.transfer.",M)
