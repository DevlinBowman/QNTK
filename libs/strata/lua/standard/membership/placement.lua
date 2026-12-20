-- Join a container's membership with a grid cell. Equal coordinates in different containers stay independent.
local a=require("lua.author")
local D=require("lua.standard.definition")
local placement={}
local x,y=a.arg("x"),a.arg("y")

function placement.cell(zone)
    return a.invoke(zone.grid.name..".cell",x,y)
end

function placement.checks(zone,owner,checks)
    local inside=a.invoke(zone.grid.name..".inside",x,y)
    checks[#checks+1]={"bounds",inside,reason=zone.name..".outside"}
    local occupants=a.invoke(zone.name..".at",owner,x,y)
    checks[#checks+1]={"vacancy",a.eq(a.count(occupants),0),reason=zone.name..".occupied"}
end

function placement.install(zone,query,action)
    local owner,member=a.arg("owner"),a.arg("member")
    local slot=zone.slot
    zone.fields[#zone.fields+1]={slot,"int",0}
    local current=a.get(member,slot)
    local candidates=a.lookup(slot,placement.cell(zone))
    local matches=a.filter(candidates,"item",a.has_member(zone.field,owner,a.var("item")))
    local inside=a.invoke(zone.grid.name..".inside",x,y)
    query("at",D.guarded_query(zone.name..".at","owner:ref x:int y:int","list",inside,matches,a.empty()))
    query("cell",D.query(zone.name..".cell","member:ref","int",current))
    local checks={{"membership",a.invoke(zone.name..".contains",owner,member),parameter="member"}}
    placement.checks(zone,owner,checks)
    local moved=zone.name..".moved"
    zone.facts.moved = D.fact(moved, "owner:ref member:ref from:int to:int")
    table.insert(zone.definitions, zone.facts.moved)
    action("move","owner:ref member:ref x:int y:int",checks,{
        a.let("previous",current),a.set(member,slot,placement.cell(zone)),
        a.emit(moved,owner,member,a.var("previous"),current),
    })
end
return placement
