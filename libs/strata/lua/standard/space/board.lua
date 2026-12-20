-- Compose cell setup, pattern matching and optional movable members from
-- one shape. The existing zone owns live occupancy and entry permissions.
local a = require("lua.author")
local args = require("lua.authoring.arguments")
local dimensions = require("lua.standard.space.dimensions")
local match = require("lua.standard.space.patterns.grid")
local square = require("lua.standard.space.patterns.square")
local populate = require("lua.standard.membership.grid").populateCells
local compose = require("lua.standard.definition").compose

local function populateBoard(grid,entities,initial)
    assert(initial==nil or type(initial)=="function","expected a cell initializer")
    populate(entities,grid,function(x,y,id)
        local values
        if initial then values=initial(x,y,id) end
        local cell = grid:cell(x,y,values)
        assert(cell.id==nil or cell.id==id,"cell id disagrees with grid order")
        cell.id=id
        return cell
    end)
end

local options = {
    name=true,width=true,height=true,x=true,y=true,marker=true,blocked=true,
    member=true,cell=true,field=true,adjacency=true,publicTransitions=true,
}

local function layout(spec,group)
    for key in pairs(spec) do assert(options[key],"unknown grid field "..tostring(key)) end
    local prefix = spec.name and spec.name.."." or ""
    local x,y = spec.x or prefix.."x",spec.y or prefix.."y"
    local marker = spec.marker or prefix.."cell"
    local axes = {x=x,y=y,marker=marker,prefix=prefix,definitions=group}
    if spec.member~=nil or spec.cell~=nil or spec.field~=nil then
        assert(spec.name and spec.cell and spec.member,"a grid with members needs name, cell and member")
        local zone = group:gridZone(spec.name,{
            member=spec.member,cell=spec.cell,field=spec.field,adjacency=spec.adjacency,
            x=x,y=y,marker=marker,blocks=spec.blocked,
            publicTransitions = spec.publicTransitions,
        })
        local function blocked(cell)
            return a.and_then(a.get(cell,marker),a.negate(zone.unoccupied(cell)))
        end
        return axes,blocked,zone
    end
    assert(spec.publicTransitions == nil, "public transitions require a grid with members")
    assert(spec.name or spec.adjacency==nil,"name the grid to expose adjacency queries")
    return axes,spec.blocked or function() return false end
end

return function(spec)
    local w,h = dimensions(spec)
    assert(spec.blocked==nil or type(spec.blocked)=="function","expected a grid blocker predicate")
    local group = require("lua.standard.definitions")()
    local axes,blocked,zone = layout(spec,group)
    local grid = match {
        source=a.arg("source"),target=a.arg("target"),width=w,height=h,
        x=axes.x,y=axes.y,blocked=blocked,
    }
    square(grid,axes,zone)
    local library = group:library()
    if zone then
        grid.zone=zone
        library=compose(library,zone:build(spec))
    elseif spec.name then
        library=compose(library,require("lua.standard.space.grid")(spec.name,spec))
    end
    for key,value in pairs(library) do grid[key]=value end
    grid.populate=args.method("grid:populate",populateBoard)
    return grid
end
