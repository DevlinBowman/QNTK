-- A legal reply has the same choices, effects and king safety as a move.
-- Only a committed turn advances play and records the position it left.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.board")
local action = require("rules.actions")
local a = S.Author
local from,to,promotion = B.from,B.to,a.arg("promotion")
local moving,reset = a.var("moving"),a.var("reset")
local clock = C.MoveLimit.clock

C.KingSafe = C.definitions:query("KingSafe","side:ref","bool",a.negate(C.Check(a.arg("side"))))
C.YourTurn = C.definitions:query("YourTurn","","bool",a.eq(B.turn,a.actor()))
C.BoardReply = S.Symbol("Query","BoardReply",{params="",returns="bool"})
C.Apply = S.Symbol("Operation","ApplyMove",{after=C.KingSafe})
C.Move = S.TargetsAction("Move",{
    {name="source",query=C.Sources},
    {name="target",query=C.moves,accepts=C.Reach,reason="unreachable"},
    {name="promotion",options=C.PromotionOptions,when=C.Promotes,otherwise=0},
},{board=C.Board,operation=C.Apply,admission=C.YourTurn,completion=C.BoardReply})
C.Legality = S.Symbol("Rule","Legality",{command=C.Move,requires=C.Reach,after=C.KingSafe})
C.Played = S.Fact("Played",C.Move.params.." unit:ref player:ref reset:bool position:list")

local history = require("rules.repetition")
local endings = require("rules.endings")
local move = S.TargetsExecute(C.Move,{
    outcome=C.Result,
    snapshot={
        a.let("moving",B.unit),
        a.let("reset",a.either(B.is(moving,C.Pawn),B.occupied(to))),
        a.let("position",C.PositionKey()),
    },
    apply={
        a.let("moving",B.unit),
        a.let("reply",C.CanPass(from,to)),
        a.set(B.state,C.passed,B.state),
        a.when(C.CanDouble(from,to),{action.double}),
        a.when(C.IsCastle(from,to),{action.castle}),
        a.when(B.occupied(to),{action.attack}),
        a.when(a.var("reply"),{action.enPassant}),
        action.relocate,
        a.when(a.negate(a.eq(promotion,0)),{action.promote}),
        a.guard(C.Legality.after(B.turn),"king in check"),
    },
    commit={
        a.set(B.state,clock,a.add(a.get(B.state,clock),1)),
        a.when(reset,{a.set(B.state,clock,0)}),
        a.set(B.state,C.Turn,B.next),
        S.Emit(C.Played,{source=from,target=to,unit=moving,promotion=promotion,
            player=a.actor(),reset=reset,position=a.var("position")}),
    },
})
return S.Compose(action.library,history,endings,move,{definitions={C.Played}})
