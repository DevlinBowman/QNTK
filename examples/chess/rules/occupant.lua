-- Each piece is a grid member. Its starting square is its public number
-- throughout the match, even after promotion or capture.
local Std = require("lua.standard")
local Grid = require("rules.grid")
local zone = Grid.zone
local a = Std.Author
local fields = Std.Definitions()
local Occupant = {
    unit = fields:field("unit","int",0).name,
    kind = fields:field("kind","int",0).name,
    side = fields:field("side","int",0).name,
    virgin = fields:field("virgin","bool",false).name,
    library = fields:library(),
}

-- Inline the zone's indexed lookup when checking many candidate squares.
local function units(square)
    return Std.At(a.get(square,zone.x),a.get(square,zone.y),{zone=zone})
end

function Occupant.occupied(square)
    return a.and_then(a.get(square,Grid.marker),a.lt(0,a.count(units(square))))
end

function Occupant.empty(square)
    return a.negate(Occupant.occupied(square))
end

-- Only take the first member where the rule requires an occupied cell.
function Occupant.at(square)
    return a.nth(units(square),1)
end

function Occupant.read(session,square,field)
    local unit = session:query_items(1,zone.occupants.name,{square})[1]
    if not unit then return 0 end
    return session:get(unit,field)
end

function Occupant.squares(session,side)
    local squares = {}
    for _,unit in ipairs(session:find(Occupant.side,side)) do
        if session:get(unit,zone.field.name)==1 then
            squares[#squares+1] = session:query_items(side,zone.cellsOf.name,{unit})[1]
        end
    end
    table.sort(squares)
    return squares
end

function Occupant.initial(cell,kind,side,virgin)
    return {
        [zone.field.name]=true, [Grid.x]=cell[Grid.x], [Grid.y]=cell[Grid.y],
        [Occupant.unit]=cell.id, [Occupant.kind]=kind,
        [Occupant.side]=side, [Occupant.virgin]=virgin,
    }
end

return Occupant
