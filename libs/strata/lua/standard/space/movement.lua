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
    local function transition(name, params)
        local fact = D.fact(name, params)
        if not zone.publicTransitions then return fact end

        local fields = {}
        for _, key in ipairs(D.parameters(params)) do fields[key] = {} end
        return D.context(fact, fields)
    end
    return {
        transition(zone.departed, "unit:ref x:int y:int"),
        transition(zone.moved, "unit:ref fromX:int fromY:int toX:int toY:int"),
    }
end

-- Read the committed destination at publication time. Switch and placement
-- keep their original group cardinality even when a later reaction moves again.
function M.inspect(session,zone,event)
    local row=session:occurrence(event)
    local program = row.program or row.name
    assert(row.kind == "fact" and (program == zone.departed or program == zone.moved), "expected a grid transition")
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
        local beforeX,beforeY=a.var(fromX),a.var(fromY)
        local changed
        if change.leave then
            writes[#writes+1]=a.set(subject,zone.field,false)
            changed=a.negate(a.get(subject,zone.field))
        else
            writes[#writes+1]=a.set(subject,zone.x,change.x)
            writes[#writes+1]=a.set(subject,zone.y,change.y)
            changed=a.negate(a.both(a.eq(x,beforeX),a.eq(y,beforeY)))
        end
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

local function requireGridZone(zone)
    assert(type(zone)=="table" and zone.grid and zone.member and zone.x and zone.y,
        "expected an occupied grid from Std.Definitions():gridZone(name, spec)")
end

-- Leaving preserves the entity and its last coordinates. Only membership
-- ends, so observers receive a departure with no destination.
function M.leave_grid(zone,name,spec)
    requireGridZone(zone)
    spec=spec or {}
    for key in pairs(spec) do
        assert(key=="public" or key=="requires" or key=="absent","unknown grid departure field "..tostring(key))
    end
    local checks={{"subject",concept=zone.member,parameter="unit",reason=spec.absent or "off grid"}}
    append(checks,spec.requires)
    return R.action(name,{params="unit:ref",settle=true,public=spec.public,requires=checks,
        apply=transition(zone,{{unit=unit,leave=true}},spec)})
end

function M.move(zone,name,spec)
    requireGridZone(zone)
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
    requireGridZone(zone)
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
    requireGridZone(zone)
    spec=spec or {}
    local checks={{"present",a.both(zone.member(unit),zone.member(other)),reason=spec.absent or "off grid"}}
    append(checks,spec.subjects)
    checks[#checks+1]={"distinct",a.negate(a.eq(unit,other)),reason=spec.duplicate or "duplicate member"}
    append(checks,spec.requires)
    local changes={relocate(zone,unit,other),relocate(zone,other,unit)}
    return R.action(name,{params="unit:ref other:ref",settle=true,public=spec.public,requires=checks,
        apply=transition(zone,changes,spec)})
end

-- Test an advance between fixed cells. Match the declared displacement
-- before probing the path, using the same blocker as line of sight.
local at=require("lua.standard.space.patterns.projection").at
local function clearCell(grid,cell)
    return a.and_then(a.get(cell,grid.marker),a.negate(grid.blocked(cell)))
end

local function unchanged(value) return value end

function M.canAdvance(grid,offset,spec)
    assert(grid and grid.marker and grid.offset and grid.blocked,"expected a material grid")
    if spec==nil then spec={} end
    for key in pairs(spec) do
        assert(key=="orient" or key=="jump","unknown advance option "..tostring(key))
    end
    assert(spec.orient==nil or type(spec.orient)=="function","expected an orientation function")
    assert(spec.jump==nil or type(spec.jump)=="boolean","expected a boolean jump option")
    local orient=spec.orient or unchanged
    local cells=a.and_then(a.get(grid.source,grid.marker),clearCell(grid,grid.target))
    local allowed=a.and_then(cells,grid:offset(offset,orient))
    if spec.jump then return allowed end

    local middle=a.var("advance.cell")
    for dx,dy in grid:between(offset) do
        local x=a.add(a.get(grid.source,grid.x),orient(dx))
        local y=a.add(a.get(grid.source,grid.y),orient(dy))
        local clear=a.any(at(x,y,{x=grid.x,y=grid.y}),"advance.cell",clearCell(grid,middle))
        allowed=a.and_then(allowed,clear)
    end
    return allowed
end

return require("lua.authoring.arguments").exports("S.Space.movement.",M)
