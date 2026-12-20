-- A legal reply uses the same move and king safety check as actual play.
-- Only a committed move changes the clock, passes the turn and records play.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.board")
local actions = require("rules.actions")
local a, D = S.Author, C.definitions
local from, to, promotion = B.from, B.to, a.arg("promotion")

C.KingSafe = D:query("KingSafe", "side:ref", "bool", a.negate(C.Check(a.arg("side"))))
C.YourTurn = D:query("YourTurn", "", "bool", a.eq(B.turn, a.actor()))
C.BoardReply = S.Symbol("Query", "BoardReply", {params = "", returns = "bool"})
C.Apply = S.Symbol("Operation", "ApplyMove", {after = C.KingSafe})
C.Move = S.TargetsAction("Move", {
    {name = "source", query = C.Sources},
    {name = "target", query = C.moves, accepts = C.moves.predicate, reason = "unreachable"},
    {name = "promotion", options = C.PromotionOptions, when = C.Promotes, otherwise = C.Promotion.none},
}, {
    board = C.Board, operation = C.Apply, admission = C.YourTurn, completion = C.BoardReply,
})
C.Legality = S.Symbol("Rule", "Legality", {
    command = C.Move, requires = C.moves.predicate, after = C.Apply.after,
})

C.Played = S.Symbol("Fact", "Played")
local played = S.Context(S.Fact(C.Played, C.Move.params .. " unit:ref player:ref reset:bool position:list"), {
    source = {}, target = {}, promotion = {}, unit = {}, player = {},
})
local history = require("rules.repetition")
local endings = require("rules.endings")

local moving = a.var("moving")
local apply = {
    a.let("moving", B.unit),
    a.let("reply", C.CanPass(from, to)),
    a.set(B.state, C.EnPassant.reply, B.state),
    a.when(C.CanDouble(from, to), {a.invoke(C.DoubleAdvance, from)}),
    a.when(C.IsCastle(from, to), {a.invoke(C.Castle, from, to)}),
    a.when(B.occupied(to), {a.invoke(C.Attack, to)}),
    a.when(a.var("reply"), {a.invoke(C.EnPassant, from, to)}),
    S.MoveTo(C.Relocate.board, C.Relocate, moving, to),
    a.when(a.negate(a.eq(promotion, C.Promotion.none)), {a.invoke(C.Promotion, moving, promotion)}),
    a.guard(C.Legality.after(B.turn), "king in check"),
}

local clock = C.MoveLimit.clock
local captured = a.lt(0, a.event_count(C.Capture, a.var("before")))
local reset = a.var("reset")
local move = S.TargetsExecute(C.Move, {
    outcome = C.Result,
    snapshot = {
        a.let("moving", B.unit),
        a.let("pawn", B.is(moving, C.Pawn)),
        a.let("position", C.PositionKey()),
        a.let("before", a.cursor()),
    },
    apply = apply,
    commit = {
        a.let("reset", a.either(a.var("pawn"), captured)),
        a.set(B.state, clock, a.add(a.get(B.state, clock), 1)),
        a.when(reset, {a.set(B.state, clock, 0)}),
        a.set(B.state, C.Position.turn, B.next),
        S.Emit(played, {
            source = from, target = to, promotion = promotion, unit = moving,
            player = a.actor(), reset = reset, position = a.var("position"),
        }),
    },
})
return S.Compose(actions, history, endings, move, {definitions = {played}})
