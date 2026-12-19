-- Rotate a footprint in a square lattice. Projection visits indexed locations,
-- while a single-subject check tests the same geometry without listing occupants.
local a=require("lua.author")
local D=require("lua.standard.definition")
local sequence=require("lua.sequence")
local M={}

-- Use the zone's coordinate index and type for both projection and
-- membership. A rulebook may further restrict that domain with where.
local function domain(spec)
    local zone=spec.zone
    if not zone then return spec end
    assert(not (spec.x or spec.y or spec.grid),"zone owns projection coordinates")
    local result=spec.result or zone.member
    assert(result==zone.cell or result==zone.member,"expected this zone's cell or member")
    local projection={}
    for key,value in pairs(spec) do projection[key]=value end
    projection.grid,projection.x,projection.y=zone.grid.name,zone.x,zone.y
    projection.offset=result==zone.cell and zone.offsetCells or zone.offsetMembers
    local field=result==zone.cell and zone.marker or zone.field
    projection.where=function(item)
        local inside=a.get(item,field)
        if spec.where then return a.both(inside,spec.where(item)) end
        return inside
    end
    return projection
end

local function scoped(spec)
    local projection=domain(spec)
    if not spec.zone then return projection end
    local located=spec.zone.located(spec.origin)
    projection.active=located
    if spec.active~=nil then projection.active=a.and_then(spec.active,located) end
    return projection
end

local function fields(spec)
    return spec.x or "x",spec.y or "y",spec.fx or "fx",spec.fy or "fy"
end

function M.displacement(origin,forward,right,spec)
    local _,_,fx,fy=fields(spec or {})
    local u,v=a.get(origin,fx),a.get(origin,fy)
    return a.add(a.mul(u,forward),a.mul(v,right)),a.sub(a.mul(v,forward),a.mul(u,right))
end

-- Grid clipping must reject an unrepresentable point before forming the
-- sum. Clamp the base on each side so the bound itself cannot overflow.
local function fits(base,delta)
    local low=a.sub(-2147483648,a.min(base,0))
    local high=a.sub(2147483647,a.max(base,0))
    return a.between(delta,low,high)
end

local function position(spec,dx,dy)
    local x,y=fields(spec)
    local col,row=a.get(spec.origin,x),a.get(spec.origin,y)
    local valid=spec.grid and a.both(fits(col,dx),fits(row,dy))
    return a.add(col,dx),a.add(row,dy),valid
end

local function filter(spec,items)
    if not spec.where then return items end
    return a.filter(items,"pattern.item",spec.where(a.var("pattern.item")))
end

local function lookup(x,y,spec)
    local first,second=fields(spec)
    return filter(spec,a.lookup_pair(first,x,second,y))
end

-- Absolute addresses use the same membership filter as oriented projections.
function M.at(x,y,spec)
    return lookup(x,y,domain(spec or {}))
end

local function merge(spec)
    assert(not spec.order or spec.order=="offset" or spec.order=="identity","unknown pattern order")
    return spec.order=="identity" and a.merge_ids or a.union
end

-- The actor supplies one guaranteed reference for the conditional loop.
-- Even reading the origin may be invalid until its source becomes active.
local function guarded(key,condition,items)
    local enabled=a.filter(a.list(a.actor()),key,condition)
    return a.flat_refs(enabled,key,items)
end

local function inline(spec,dx,dy)
    if spec.zone then return spec.offset(spec.origin,dx,dy) end
    local x,y,valid=position(spec,dx,dy)
    local items=M.at(x,y,{x=spec.x,y=spec.y})
    if not valid then return items end
    local inside=a.invoke(spec.grid..".inside",x,y)
    return guarded("pattern.point",a.and_then(valid,inside),items)
end

-- Inline constant offsets in an expression for rulebooks without template entities.
function M.project(spec)
    spec=scoped(spec)
    local collect=merge(spec)
    local result=a.empty()
    for _,point in ipairs(sequence(spec.offsets,"pattern offsets")) do
        local forward,right=assert(point.forward),assert(point.right)
        local dx,dy=M.displacement(spec.origin,forward,right,spec)
        result=collect(result,inline(spec,dx,dy))
    end
    result=filter(spec,result)
    if spec.active==nil then return result end
    return guarded("pattern.origin",spec.active,result)
end

local function locations(spec,apply)
    local point=a.var("pattern.offset")
    local forward,right=a.get(point,spec.forward or "forward"),a.get(point,spec.right or "right")
    local dx,dy=M.displacement(spec.origin,forward,right,spec)
    local steps
    if spec.grid then
        local x,y,valid=position(spec,a.var("pattern.dx"),a.var("pattern.dy"))
        local inside=a.invoke(spec.grid..".inside",x,y)
        steps={
            a.let("pattern.dx",dx),a.let("pattern.dy",dy),
            a.when(valid,{a.when(inside,apply(x,y))}),
        }
    else
        local x,y=position(spec,dx,dy)
        steps=apply(x,y)
    end
    local visit=a.each(spec.points,"pattern.offset",steps)
    if spec.active~=nil then return a.when(spec.active,{visit}) end
    return visit
end

local function projection(name,spec)
    local collect=merge(spec)
    local items=a.var("pattern.items")
    local visit=locations(spec,function(x,y)
        return {a.assign("pattern.items",collect(items,lookup(x,y,spec)))}
    end)
    return {kind="query",name=name,params=spec.params,result="list",body={
        a.let("pattern.items",a.empty()),visit,a.finish(items),
    }}
end

local function membership(name,spec)
    local target=a.arg("subject")
    local first,second=fields(spec)
    local matched=a.var("pattern.matched")
    local visit=locations(spec,function(x,y)
        local here=a.both(a.eq(a.get(target,first),x),a.eq(a.get(target,second),y))
        return {a.when(a.negate(matched),{a.assign("pattern.matched",here)})}
    end)
    if spec.where then visit=a.when(spec.where(target),{visit}) end
    return {kind="query",name=name,params=spec.params.." subject:ref",result="bool",body={
        a.let("pattern.matched",false),visit,a.finish(matched),
    }}
end

function M.define(name,spec)
    spec=scoped(spec)
    assert(spec.points and spec.origin and spec.params,"expected points, origin and pattern parameters")
    local record={project=name,contains=name..".contains",order=spec.order or "offset",grid=spec.grid}
    if spec.zone then
        record.zone=spec.zone.name
        record.result=(spec.result or spec.zone.member).name
    end
    return {records={Pattern={[name]=record}},definitions={
        projection(name,spec),membership(record.contains,spec),
    }}
end

return require("lua.authoring.arguments").exports("S.Space.",M)
