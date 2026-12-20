-- Castling rights survive obstructions. Only an attempted castle tests
-- the rook's path and the king's safety through the intermediate square.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.board")
local a = S.Author
local castle = C.Castle
local side, corner = a.arg("side"), a.arg("corner")

local function unmoved(file, piece)
    local unit = a.var("candidate")
    local home = B.square(file, a.get(side, C.home))
    local eligible = a.both(B.is(unit, piece), a.get(unit, C.unmoved))
    local friendly = a.eq(a.get(unit, C.side), side)
    return a.any(B.units(home), "candidate", a.both(eligible, friendly))
end

local corners = S.Options(castle.flanks, function(flank) return flank.corner end)
local pair = a.both(unmoved(castle.home, castle.piece), unmoved(corner, castle.partner))
local valid = a.both(C.Player(side), corners:test(corner))
C.CastlingRight = C.definitions:query("CastlingRight", "side:ref corner:int", "bool", a.and_then(valid, pair))

local atHome = a.both(a.eq(B.file, castle.home), a.eq(B.rank, B.home))
local steps = {
    a.guard(atHome, "king away from home"),
    a.guard(a.negate(C.Check(B.side)), "castling out of check"),
}
for _, flank in ipairs(castle.flanks) do
    local rook = B.square(flank.corner, B.rank)
    local cross = B.square(flank.cross, B.rank)
    steps[#steps + 1] = a.when(a.eq(B.targetFile, flank.finish), {
        a.guard(C.CastlingRight(B.side, flank.corner), "no castling right"),
        a.guard(C.Travel(rook, cross), "obstructed castle"),
        a.guard(a.negate(C.Threat(B.side, cross)), "crossing attacked"),
        S.MoveTo(C.Relocate.board, C.Relocate, B.occupant(rook), cross),
    })
end

return S.Procedure(castle, B.pair, steps)
