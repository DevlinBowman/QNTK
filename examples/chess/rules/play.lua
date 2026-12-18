-- Move is the transaction boundary. Apply the piece's chosen movement,
-- transfer its occupant and check the complete position before passing play.
local a = require("lua.author")
local D = require("lua.standard.definition")
local Chess = require("chess")
local Choice = require("rules.choice")
local Movers = require("rules.movers")
local Clock = require("rules.clock")
local Promotion = require("rules.promotion")
local reachable = D.invoker(require("rules.movement").Reachable)
local inCheck = D.invoker(require("rules.geometry").InCheck)
local transfer = D.invoker(require("rules.transfer").Transfer)
local source,target = a.arg("source"),a.arg("target")
local board,side = a.ref(1),a.get(a.actor(),"seat")

local ValidateMove = D.procedure("ValidateMove",Choice.params,{
    a.guard(a.eq(a.get(board,"turn"),side),"wrong turn"),
    a.guard(a.eq(a.get(source,"side"),side),"not your piece"),
    a.guard(reachable(source,target),"unreachable square"),
    a.guard(Choice.valid(),Choice.rejection),
})

local Move = D.command(Chess.Move.symbol.name,ValidateMove.params,D.steps(
    Choice.validate(ValidateMove),
    a.let("piece",a.get(source,"kind")), a.let("unit",a.get(source,"unit")),
    a.let("step",a.opening()), a.let("square",target),
    Clock.tick, Clock.onPawnMove,
    Movers.apply(Choice.movement),
    transfer(source,target,a.var("square"),a.var("step")),
    Promotion.apply(target,Choice.promotion),
    a.guard(a.negate(inCheck(side)),"king in check"),
    a.set(board,"turn",a.sub(3,side)),
    Choice.record()
))

return {ValidateMove=ValidateMove,Move=Move,Moved=Choice.Moved}
