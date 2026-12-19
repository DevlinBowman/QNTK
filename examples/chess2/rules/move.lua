-- The command owns turn admission and publication. A hypothetical reply
-- uses the very same board changes and final king safety as actual play.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.board")
local action = require("rules.actions")
local a = S.Author
local from,to,promotion = B.from,B.to,a.arg("promotion")
local moving = a.var("moving")
local params = C.Move.params
C.Played = S.Fact("Played",params.." unit:ref player:ref reset:bool position:list")
C.KingSafe = C.definitions:query("KingSafe","side:ref","bool",a.negate(C.Check(a.arg("side"))))
C.Legality = S.Symbol("Rule","Legality",{command=C.Move,requires=C.Reach,after=C.KingSafe})
C.Apply = S.Symbol("Operation","ApplyMove",{rule=C.Legality})
local apply = S.Procedure(C.Apply,params,{
    a.let("moving",B.unit),
    a.let("promotes",C.Promotes(from,to)),
    a.guard(a.either(a.var("promotes"),a.eq(promotion,0)),"unexpected promotion"),
    a.let("reply",C.CanPass(from,to)),
    a.set(B.state,C.passed,B.state),
    a.when(C.CanDouble(from,to),{action.double}),
    a.when(C.IsCastle(from,to),{action.castle}),
    a.when(B.occupied(to),{action.attack}),
    a.when(a.var("reply"),{action.enPassant}),
    action.relocate,
    a.when(a.var("promotes"),{action.promote}),
    a.guard(C.Legality.after(B.turn),"king in check"),
})

local history = require("rules.repetition")
local endings = require("rules.endings")
local clock = C.MoveLimit.clock
local reset = a.var("reset")
local Move = S.Command(C.Legality.command,params,{
    a.guard(a.eq(B.turn,a.actor()),"wrong turn"),
    a.guard(a.negate(C.Stopped()),"game over"),
    a.guard(C.Legality.requires(from,to),"unreachable"),
    a.guard(a.eq(B.side,B.turn),"not your piece"),
    a.let("moving",B.unit),
    a.let("reset",a.either(B.is(moving,C.Pawn),B.occupied(to))),
    a.let("position",a.empty()),
    a.when(a.negate(reset),{a.assign("position",C.PositionKey())}),
    S.Invoker(apply)(from,to,promotion),
    a.set(B.state,clock,a.add(a.get(B.state,clock),1)),
    a.when(reset,{a.set(B.state,clock,0)}),
    a.set(B.state,C.Turn,B.next),
    S.Emit(C.Played,{source=from,target=to,unit=moving,promotion=promotion,
        player=a.actor(),reset=reset,position=a.var("position")}),
})
return S.Compose(action.library,history,endings,{definitions={apply,Move,C.Played}})
