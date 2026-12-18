-- A transfer captures the occupant it displaces. Normally the occupied
-- square is the destination. En passant supplies a different square.
local S = require("lua.standard")
local a = require("lua.author")
local occupied = require("rules.steps").occupied
local source, target, square = a.arg("source"), a.arg("target"), a.arg("square")

return function(transfer)
    return S.Rule "Capture" {
        on = transfer,
        when = occupied(square),
        publish = "Captured",
        fields = {
            source = source, target = target, square = square, step = a.arg("step"),
            attacker = a.get(source,"unit"), victim = a.get(square,"unit"),
            victimKind = a.get(square,"kind"), victimSide = a.get(square,"side"),
        },
    }
end
