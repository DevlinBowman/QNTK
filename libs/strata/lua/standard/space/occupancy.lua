-- A grid distinguishes physical presence from blocking. An invalid address
-- is never clear, even if there are no indexed members at those coordinates.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard.symbols")

local Traits=require("lua.standard.traits")
local R=require("lua.standard.rulebook")
local Grid=require("lua.standard.space.movement")

-- Ordinary clearance wins before special passage. The order of the
-- declarations breaks ties between free grants and keeps attribution stable.
local function entry(self,zone,policy)
    local unit=a.arg("unit")
    local grants={Clear={priority=0,where=zone.clear(Grid.destination(zone))}}
    for i,trait in ipairs(policy and policy.traits or {}) do
        if trait.ignoreOccupancy then
            assert(trait.ignoreOccupancy==true and not grants[trait.name],"invalid occupancy grant")
            grants[trait.name]={priority=i,where=Traits.active(trait,unit)}
        end
    end
    return R.extend(R.permission(self,Grid.params),self,grants)
end

return function(zone,name,spec)
    local x,y=a.arg("x"),a.arg("y")
    local pair="x:int y:int"
    zone.entry=S.executable("Permission",spec.entry or name..".enter",{build=entry})
    zone.blockers=S.executable("Query",name..".blockers",{
        result=zone.member,
        build=function(self,grid,policy)
            local items=grid.at(x,y)
            local subject=a.var("occupant")
            local blocks
            if spec.blocks then blocks=spec.blocks(subject,policy) end
            local exempt=Traits.has(policy and policy.traits,"nonblocking",subject)
            if exempt then
                local solid=a.negate(exempt)
                if blocks~=nil then solid=a.both(blocks,solid) end
                blocks=solid
            end
            if blocks~=nil then items=a.filter(items,"occupant",blocks) end
            return D.export(D.query(self,pair,"list",items))
        end,
    })
    zone.clear=S.executable("Query",name..".clear",{
        returns="bool",
        build=function(self,grid,policy)
            local empty=a.eq(a.count(grid.blockers(x,y)),0)
            -- Terrain can close a coordinate without introducing a
            -- fictitious occupant into the member or targeting indexes.
            local blocked=spec.obstructed and spec.obstructed(grid,x,y,policy)
            if blocked then empty=a.both(empty,a.negate(blocked)) end
            return D.export(D.guarded_query(self,pair,"bool",grid.grid.inside(x,y),empty,false))
        end,
    })
    zone.unoccupied=S.executable("Query",spec.unoccupied or name..".unoccupied",{
        inputs={zone.cell},returns="bool",
        build=function(self,grid)
            local item=a.arg("spot")
            local clear=grid.clear(a.get(item,grid.x),a.get(item,grid.y))
            return D.export(D.guarded_query(self,"spot:ref","bool",grid.cell(item),clear,false))
        end,
    })
end
