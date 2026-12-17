-- Apply board-wide destination restrictions to the mover's own rules.
-- The full command still tests the resulting position for king safety.
local a = require("lua.author")
local D = require("lua.standard.definition")
local B = require("rules.board")
local eq, get, both, either = a.eq, a.get, a.both, a.either
local from, to = a.arg("source"), a.arg("target")
local side = get(from,"side")
local Movers = require("rules.movers")
local Castling = require("rules.castling")

local function reachable()
    local available = both(a.negate(eq(side,get(to,"side"))),a.negate(eq(get(to,"kind"),B.king)))
    local move = Movers.reachable(either(a.invoke("Attacks",from,to),Castling.allowed()))
    return a.and_then(both(get(to,"cell"),available),move)
end

return {
    D.query("Reachable","source:ref target:ref","bool",reachable()),
    D.query("Destinations","source:ref","list",a.filter(a.lookup("cell",true),"square",
        a.invoke("Reachable",from,a.var("square")))),
}
