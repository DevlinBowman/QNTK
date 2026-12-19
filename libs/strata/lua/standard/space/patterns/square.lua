-- A fixed square grid owns the coordinate fields used by its line patterns.
-- Only occupants change during play. The game decides which ones block a line.
local args = require("lua.authoring.arguments")
local integer = require("lua.standard.authoring.parameter").integer

local function coordinates(grid,x,y,rising,falling,marker)
    local horizontal = integer(1,grid.width)
    local vertical = integer(1,grid.height)
    return args.method("grid:cell",function(_,column,row,values)
        horizontal(column,x)
        vertical(row,y)
        local cell = {[x]=column,[y]=row,[rising]=column-row,[falling]=column+row}
        if marker then cell[marker]=true end
        if values~=nil then
            assert(type(values)=="table","expected cell fields")
            for key,value in pairs(values) do
                assert(cell[key]==nil,"cannot override grid coordinate "..tostring(key))
                cell[key] = value
            end
        end
        return cell
    end)
end

return function(grid,spec,zone)
    local definitions = spec.definitions
    local x,y = spec.x,spec.y
    assert(type(grid.blocked)=="function","line patterns require a blocker test")
    assert(type(x)=="string" and type(y)=="string","expected grid coordinate names")
    assert(grid.width+grid.height<=2147483647,"grid diagonal exceeds integer range")
    local prefix = spec.prefix or ""
    local rising,falling = prefix.."rising",prefix.."falling"
    local names = {x,y,rising,falling,spec.marker}
    local seen = {}
    for _,name in ipairs(names) do
        assert(not seen[name],"duplicate grid coordinate "..name)
        seen[name] = true
    end
    if not zone then
        definitions:field(x,"int",0)
        definitions:field(y,"int",0)
        if spec.marker then definitions:field(spec.marker,"bool",false) end
    end
    definitions:field(rising,"int",0)
    definitions:field(falling,"int",0)
    grid.x,grid.y,grid.marker = x,y,spec.marker
    grid.candidateCells = args.method("grid:candidateCells",require("lua.standard.space.patterns.candidates"))
    if grid.marker then
        grid.search = args.method("grid:search",require("lua.standard.space.patterns.search"))
    end
    grid.cell = coordinates(grid,x,y,rising,falling,spec.marker)
    grid.orthogonal = grid:lines(prefix.."Straights",{{x,y},{y,x}})
    grid.diagonal = grid:lines(prefix.."Diagonals",{{rising,y},{falling,y}})
end
