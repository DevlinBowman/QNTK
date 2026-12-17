-- Frozen v2 reader from 45876de. Used only to restore saves before migration.
-- Describe movement before the final king safety check. Pawns and castling
-- have non-capturing moves that differ from their attack patterns.
local a = require("lua.author")
local D = require("lua.standard.definition")
local B = require("migrations.v2.board")
local eq, get, both, either = a.eq, a.get, a.both, a.either
local from, to = a.arg("source"), a.arg("target")
local side, kind = get(from,"side"), get(from,"kind")
local x, y = get(from,"file"), get(from,"rank")
local tx, ty = get(to,"file"), get(to,"rank")
local dx = a.abs(a.sub(tx,x))
local home = a.sub(a.mul(side,7),6)
local Pawn = require("migrations.v2.pawn")
local function empty(square) return eq(get(square,"kind"),0) end

local function castle(file, rookFile, crossing)
    local rook = a.invoke("Square",rookFile,y)
    local middle = a.invoke("Square",crossing,y)
    local clear = both(empty(to),empty(middle))
    if file==3 then clear = both(clear,empty(a.invoke("Square",2,y))) end
    local valid = both(get(rook,"virgin"),both(eq(get(rook,"side"),side),eq(get(rook,"kind"),B.rook)))
    return a.and_then(eq(tx,file),both(both(clear,valid),
        a.negate(a.invoke("Threatened",side,middle))))
end

local function castling()
    local origin = both(eq(kind,B.king),both(eq(x,5),eq(y,home)))
    local route = both(eq(ty,y),both(eq(dx,2),get(from,"virgin")))
    return a.and_then(both(origin,route),a.and_then(a.negate(a.invoke("InCheck",side)),
        either(castle(7,8,6),castle(3,1,4))))
end

local function reachable()
    local available = both(a.negate(eq(side,get(to,"side"))),a.negate(eq(get(to,"kind"),B.king)))
    local move = either(a.and_then(eq(kind,B.pawn),Pawn.reachable),
        a.and_then(a.negate(eq(kind,B.pawn)),either(a.invoke("Attacks",from,to),castling())))
    return a.and_then(both(get(to,"cell"),available),move)
end

return {
    D.query("Reachable","source:ref target:ref","bool",reachable()),
    D.query("Destinations","source:ref","list",a.filter(a.lookup("cell",true),"square",
        a.invoke("Reachable",from,a.var("square")))),
}
