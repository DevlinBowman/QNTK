-- The same predicate narrows the offered destinations and admits the
-- chosen square. Final king safety belongs to the complete transaction.
local Std = require("lua.standard")
local a = Std.Author
local P = require("rules.position")
local Turn = require("rules.turn")
local Board = require("rules.board")
local Geometry = require("rules.geometry")
local Movers = require("rules.movers")
local from,to = P.grid.source,P.grid.target
local differentSide = a.negate(a.eq(a.get(from,P.side),a.get(to,P.side)))
local notKing = a.negate(a.eq(a.get(to,P.kind),Board.king))
local available = a.both(a.get(to,P.cell),a.both(differentSide,notKing))
local movement = Movers.reachable(Geometry.attacks(from,to))

local kingSafe = a.negate(Geometry.inCheck(Turn.side))
local Reachable = Std.Query("Reachable",Geometry.Attacks.params,"bool",a.and_then(available,movement))
local reachable = Std.Invoker(Reachable)
local Destinations = Std.Query("Destinations","source:ref","list",
    a.filter(a.lookup(P.cell,true),"square",reachable(from,a.var("square"))))

return {
    Reachable=Reachable, Destinations=Destinations,
    requireReachable=a.guard(reachable(from,to),"unreachable square"),
    requireSafeKing=a.guard(kingSafe,"king in check"),
    definitions={Reachable,Destinations},
}
