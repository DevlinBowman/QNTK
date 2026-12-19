-- The host supplies the number of complete legal replies. Strata owns
-- check, both terminal predicates and the material visible on the board.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.board")
local a,D = S.Author,C.definitions
local stuck = a.eq(a.arg("replies"),0)
C.Checkmate = D:query("Checkmate","replies:int","bool",a.and_then(stuck,C.Check(B.turn)))
C.Stalemate = D:query("Stalemate","replies:int","bool",a.and_then(stuck,C.KingSafe(B.turn)))

-- Sufficient cases only. Proving every possible dead position needs more.
local unit = a.var("piece")
local other = a.filter(C.Board.members(),"piece",a.negate(B.is(unit,C.King)))
local knight = a.both(a.eq(a.count(other),1),a.any(other,"piece",B.is(unit,C.Knight)))
local sum = a.add(a.get(unit,"file"),a.get(unit,"rank"))
local even = a.eq(a.mul(2,a.div(sum,2)),sum)
local function onlyBishops(color)
    local fits = a.both(B.is(unit,C.Bishop),color)
    return a.negate(a.any(other,"piece",a.negate(fits)))
end
C.DeadPosition = D:query("DeadPosition","","bool",
    a.either(knight,a.either(onlyBishops(even),onlyBishops(a.negate(even)))))

C.Resign = S.Symbol("Action","Resign",{player=C.Player})
C.ClaimDraw = S.Symbol("Action","ClaimDraw",{grounds={C.Repetition,C.MoveLimit}})
local resign = S.Command(C.Resign,"",{
    a.guard(a.eq(B.turn,a.actor()),"wrong turn"),
    a.guard(a.negate(a.get(B.state,C.resigned)),"game over"),
    a.set(B.state,C.resigned,true),
})
return {definitions={resign}}
