-- A transfer captures the occupant it displaces. Normally the occupied
-- square is the destination. En passant supplies a different square.
local Grid = require("rules.grid")
local Occupant = require("rules.occupant")
local Std = require("lua.standard")
local a = Std.Author
local source, target, square = Grid.source, Grid.target, a.arg("square")

return function(transfer)
    return Std.Rule "Capture" {
        on = transfer,
        when = Occupant.occupied(square),
        publish = "Captured",
        fields = {
            source = source, target = target, square = square, step = a.arg("step"),
            attacker = a.get(Occupant.at(source),Occupant.unit), victim = a.get(Occupant.at(square),Occupant.unit),
            victimKind = a.get(Occupant.at(square),Occupant.kind), victimSide = a.get(Occupant.at(square),Occupant.side),
        },
    }
end
