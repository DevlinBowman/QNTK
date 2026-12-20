-- A shared grid zone indexes members at their live coordinates. Its cells
-- have stable identities and multiple members can occupy the same cell.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard.symbols")
local grid=require("lua.standard.space.grid")
local location=require("lua.standard.space.location")
local pattern=require("lua.standard.space.patterns.projection")
local M={}

local dimensions=require("lua.standard.space.dimensions")

-- Allocate material cells only for games that address them by identity.
-- Geometry-only grids require no entities.
function M.populateCells(entities,shape,cell)
    local w,h=dimensions(shape)
    for y=1,h do
        for x=1,w do
            local id=#entities+1
            entities[id]=cell(x,y,id)
        end
    end
end

function M.populate(zone,entities,shape)
    assert(S.is(zone,"Zone") and zone.marker,"expected a grid zone")
    M.populateCells(entities,shape,function(x,y,id)
        return {id=id,[zone.x.name]=x,[zone.y.name]=y,[zone.marker.name]=true}
    end)
end

local function query(name,result,params,expression,contains,condition)
    return S.executable("Query",name,{
        contains=contains,result=result,
        build=function(self,zone)
            local value=expression(zone)
            if condition then return D.export(D.guarded_query(self,params,"list",condition(zone),value,a.empty())) end
            return D.export(D.query(self,params,"list",value))
        end,
    })
end

local function operations(name,spec,cell,member)
    local x,y=a.arg("x"),a.arg("y")
    local cells=query(spec.cells or name..".cells",cell,"",function(zone) return a.lookup(zone.marker,true) end,cell)
    local members=query(spec.members or name..".members",member,"",function(zone) return a.lookup(zone.field,true) end,member)
    local function inside(zone) return zone.grid.inside(x,y) end
    local at=query(name..".at",member,"x:int y:int",function(zone) return pattern.at(x,y,{zone=zone}) end,nil,inside)
    local cellsAt=query(name..".cellsAt",cell,"x:int y:int",function(zone) return pattern.at(x,y,{zone=zone,result=cell}) end,nil,inside)
    local function related(key,subject,result,operation)
        local parameter=subject.name:lower()
        return S.executable("Query",key,{
            inputs={subject},result=result,
            build=function(self,zone)
                local item=a.arg(parameter)
                local items=operation(a.get(item,zone.x),a.get(item,zone.y))
                return D.export(D.guarded_query(self,parameter..":ref","list",a.invoke(subject,item),items,a.empty()))
            end,
        })
    end
    return {cells=cells,members=members,at=at,cellsAt=cellsAt,
        occupants=related(spec.occupants or name..".occupants",cell,member,at),
        cellsOf=related(name..".cellsOf",member,cell,cellsAt)}
end

local function build(zone,shape,policy)
    local geometry=grid(zone.grid.name,{width=shape.width,height=shape.height,adjacency=zone.adjacency})
    local record={grid=zone.grid.name,field=zone.field.name,exclusive=zone.exclusive,
        cell=zone.cell.name,accepts=zone.member.name}
    local definitions=require("lua.standard.space.movement").facts(zone)
    record.departed = S.name(zone.departed, "Fact")
    record.moved = S.name(zone.moved, "Fact")
    local function install(key,...)
        local op=zone[key]
        record[key]=op.name
        definitions[#definitions+1]=op:build(zone,...)
    end
    for _,key in ipairs({"cells","members","at","cellsAt","occupants","cellsOf"}) do install(key) end
    install("blockers",policy)
    install("clear",policy)
    install("unoccupied")
    location.install(zone,definitions,record,shape)
    record.entry=zone.entry.name
    return D.compose(geometry,zone.entry:build(zone,policy),{
        definitions=definitions,records={Zone={[zone.name]=record}},
    })
end

function M.define(group,name,spec)
    local visible={visibility=spec.visibility}
    local x=group:field(spec.x or name..".x","int",0,visible)
    local y=group:field(spec.y or name..".y","int",0,visible)
    local marker=group:field(spec.marker or name..".isCell","bool",false,visible)
    local field=group:field(spec.field or name..".present","bool",false,{claim=spec.exclusive})
    local function classified(label,property)
        return group:concept(label,{where=function(item) return a.get(item,property) end})
    end
    local cell=classified(assert(spec.cell),marker)
    local member=classified(assert(spec.member),field)
    local zone=operations(name,spec,cell,member)
    local gridName=spec.grid or name..".grid"
    zone.grid=S.define("Grid",gridName,{inside=S.define("Query",gridName..".inside",{returns="bool"})})
    zone.contains,zone.accepts=member,member
    zone.cell,zone.member,zone.field,zone.marker=cell,member,field,marker
    zone.x,zone.y,zone.exclusive,zone.adjacency=x,y,spec.exclusive,spec.adjacency or "orthogonal"
    location.declare(zone,name,spec)
    require("lua.standard.space.occupancy")(zone,name,spec)
    local public = spec.publicTransitions
    assert(public == nil or type(public) == "boolean", "expected boolean publicTransitions")
    local function transition(key)
        local event = spec[key] or name .. "." .. key
        if public and type(event) == "string" then return S.define("Fact", event) end
        return event
    end

    zone.publicTransitions = public
    zone.departed = transition("departed")
    zone.moved = transition("moved")
    zone.build=build
    return S.executable("Zone",name,zone)
end

return M
