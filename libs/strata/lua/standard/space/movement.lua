-- Compile a grid displacement, placement or exchange as one rulebook action.
-- Capture positions before atomic writes so observers see the completed board.
local a=require("lua.author")
local R=require("lua.standard.rulebook")
local D=require("lua.standard.definition")
local M={}
local unit,other,spot=a.arg("unit"),a.arg("other"),a.arg("spot")
local dx,dy=a.arg("dx"),a.arg("dy")
M.params="unit:ref dx:int dy:int"

local function append(items,extra)
    for _,v in ipairs(extra or {}) do items[#items+1]=v end
end

function M.facts(zone)
    return {
        D.fact(zone.departed,"unit:ref x:int y:int"),
        D.fact(zone.moved,"unit:ref fromX:int fromY:int toX:int toY:int"),
    }
end

-- Read the committed destination at publication time. Switch and placement
-- keep their original group cardinality even when a later reaction moves again.
function M.inspect(session,zone,event)
    local row=session:occurrence(event)
    assert(row.kind=="fact" and (row.name==zone.departed or row.name==zone.moved),"expected a grid transition")
    local change=row.inputs
    local unit=change.unit
    local result={unit=unit,fromX=change.fromX or change.x,fromY=change.fromY or change.y,
        action=session:context(event).action}
    if session:at(event,unit,zone.field.name)==1 then
        result.toX=session:at(event,unit,zone.x.name)
        result.toY=session:at(event,unit,zone.y.name)
    end
    return result
end

function M.same(zone,first,second)
    return zone.same(first,second)
end

function M.to(zone,operation,subject,destination)
    local function delta(field) return a.sub(a.get(destination,field),a.get(subject,field)) end
    return a.invoke(operation,subject,delta(zone.x),delta(zone.y))
end

-- Filter cells through the same displacement and permission check as the action.
function M.destinations(zone,operation,subject,candidates)
    local name=require("lua.symbol").name(operation,"Action")
    local spot=a.var("grid.candidate")
    local valid=M.to(zone,name..".allowed",subject,spot)
    return a.filter(candidates or zone.neighbors(subject),"grid.candidate",a.both(zone.cell(spot),valid))
end

function M.destination(zone)
    return a.add(a.get(unit,zone.x),dx),a.add(a.get(unit,zone.y),dy)
end

local function transition(zone,changes,spec)
    local steps,writes,events={},{},{}
    for i,change in ipairs(changes) do
        local subject=change.unit
        local x,y=a.get(subject,zone.x),a.get(subject,zone.y)
        local fromX,fromY="grid.fromX"..i,"grid.fromY"..i
        steps[#steps+1]=a.let(fromX,x)
        steps[#steps+1]=a.let(fromY,y)
        writes[#writes+1]=a.set(subject,zone.x,change.x)
        writes[#writes+1]=a.set(subject,zone.y,change.y)
        local beforeX,beforeY=a.var(fromX),a.var(fromY)
        local changed=a.negate(a.both(a.eq(x,beforeX),a.eq(y,beforeY)))
        local departure={a.emit(zone.departed,subject,beforeX,beforeY)}
        if change.record then
            departure[#departure+1]=a.emit(change.record,subject,beforeX,beforeY,x,y)
        end
        events[#events+1]=a.when(changed,departure)
    end
    append(writes,spec.write)
    append(events,spec.publish)
    steps[#steps+1]=a.batch(writes)
    steps[#steps+1]=a.together(events)
    return steps
end

function M.move(zone,name,spec)
    spec=spec or {}
    local x,y=M.destination(zone)
    local checks={{"subject",concept=zone.member,parameter="unit",reason=spec.absent or "off grid"}}
    append(checks,spec.beforeBounds)
    checks[#checks+1]={"bounds",zone.grid.inside(x,y),reason="outside grid"}
    append(checks,spec.requires)
    checks[#checks+1]={"occupancy",permission=spec.permission or zone.entry,reason=spec.blocked or "occupied"}
    local change={unit=unit,x=x,y=y,record=zone.moved}
    local move=R.action(name,{params=M.params,settle=true,public=spec.public,requires=checks,apply=transition(zone,{change},spec)})
    function move.to(subject,target) return M.to(zone,name,subject,target) end
    function move.destinations(subject,candidates) return M.destinations(zone,name,subject,candidates) end
    return move
end

local function relocate(zone,subject,to)
    return {unit=subject,x=a.get(to,zone.x),y=a.get(to,zone.y)}
end

function M.place(zone,name,spec)
    spec=spec or {}
    local checks={
        {"present",concept=zone.member,parameter="unit",reason=spec.absent or "off grid"},
        {"destination",concept=zone.cell,parameter="spot",reason=spec.invalid or "expected cell"},
    }
    append(checks,spec.requires)
    local params="unit:ref spot:ref"..(spec.extra and " "..spec.extra or "")
    local change=relocate(zone,unit,spot)
    return R.action(name,{params=params,settle=true,public=spec.public,requires=checks,apply=transition(zone,{change},spec)})
end

function M.exchange(zone,name,spec)
    spec=spec or {}
    local checks={{"present",a.both(zone.member(unit),zone.member(other)),reason=spec.absent or "off grid"}}
    append(checks,spec.subjects)
    checks[#checks+1]={"distinct",a.negate(a.eq(unit,other)),reason=spec.duplicate or "duplicate member"}
    append(checks,spec.requires)
    local changes={relocate(zone,unit,other),relocate(zone,other,unit)}
    return R.action(name,{params="unit:ref other:ref",settle=true,public=spec.public,requires=checks,
        apply=transition(zone,changes,spec)})
end

return require("lua.authoring.arguments").exports("S.Space.movement.",M)
