-- A transfer captures the occupant it displaces. Normally the occupied
-- square is the destination. En passant supplies a different square.
local P = require("rules.position")
local Std = require("lua.standard")
local a = Std.Author
local occupied = require("rules.steps").occupied
local source, target, square = P.grid.source, P.grid.target, a.arg("square")

return function(transfer)
    return Std.Rule "Capture" {
        on = transfer,
        when = occupied(square),
        publish = "Captured",
        fields = {
            source = source, target = target, square = square, step = a.arg("step"),
            attacker = a.get(source,P.unit), victim = a.get(square,P.unit),
            victimKind = a.get(square,P.kind), victimSide = a.get(square,P.side),
        },
    }
end
