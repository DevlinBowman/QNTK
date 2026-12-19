-- One command owns admission, consequences and final king safety.
-- A failed guard rolls back the entire move, including captures and rook movement.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.board")
local action = require("rules.actions")
local a = S.Author
local from,to = B.from,B.to
local moving = a.var("moving")
local reset = a.either(B.is(moving,C.Pawn),B.occupied(to))
local Played = S.Fact("Played",B.pair.." unit:ref promotion:int")

C.KingSafe = C.definitions:query("KingSafe","side:ref","bool",a.negate(C.Check(a.arg("side"))))
C.Legality = S.Symbol("Rule","Legality",{command=C.Move,requires=C.Reach,after=C.KingSafe})
local Move = S.Command(C.Legality.command,B.pair.." promotion:int",{
    a.guard(a.eq(B.turn,a.actor()),"wrong turn"),
    a.guard(a.negate(a.get(B.state,C.resigned)),"game over"),
    a.guard(a.both(C.Square(from),C.Square(to)),"expected squares"),
    a.guard(B.occupied(from),"empty source"),
    a.let("moving",B.unit),
    a.guard(a.eq(B.side,B.turn),"not your piece"),
    a.guard(C.Legality.requires(from,to),"unreachable"),
    a.let("promotes",C.Promotes(from,to)),
    a.guard(a.either(a.var("promotes"),a.eq(a.arg("promotion"),0)),"unexpected promotion"),
    a.let("reply",C.CanPass(from,to)),
    a.set(B.state,C.passed,B.state),
    a.set(B.state,C.quiet,a.add(a.get(B.state,C.quiet),1)),
    a.when(reset,{a.set(B.state,C.quiet,0)}),
    a.when(C.CanDouble(from,to),{action.double}),
    a.when(C.IsCastle(from,to),{action.castle}),
    a.when(B.occupied(to),{action.attack}),
    a.when(a.var("reply"),{action.enPassant}),
    action.relocate,
    a.when(a.var("promotes"),{action.promote}),
    a.guard(C.Legality.after(B.turn),"king in check"),
    a.set(B.state,C.Turn,B.next),
    S.Emit(Played,{source=from,target=to,unit=moving,promotion=a.arg("promotion")}),
})

return S.Compose(action.library,{definitions={Move,Played}})
