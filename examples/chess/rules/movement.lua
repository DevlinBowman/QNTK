-- The candidate list and final admission use the same destination rule.
-- King safety still depends on the resulting position.
local a = require("lua.author")
local D = require("lua.standard.definition")
local B = require("rules.board")
local Geometry = require("rules.geometry")
local Movers = require("rules.movers")
local from,to = a.arg("source"),a.arg("target")
local opponentOrEmpty = a.negate(a.eq(a.get(from,"side"),a.get(to,"side")))
local notKing = a.negate(a.eq(a.get(to,"kind"),B.king))
local available = a.both(a.get(to,"cell"),a.both(opponentOrEmpty,notKing))
local movement = Movers.reachable(D.invoker(Geometry.Attacks)(from,to))

local Reachable = D.query("Reachable",Geometry.Attacks.params,"bool",a.and_then(available,movement))
local Destinations = D.query("Destinations","source:ref","list",
    a.filter(a.lookup("cell",true),"square",D.invoker(Reachable)(from,a.var("square"))))

return {
    Reachable=Reachable, Destinations=Destinations,
    definitions={Reachable,Destinations},
}
