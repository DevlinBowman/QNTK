-- Move is one transaction. King safety is checked after every effect,
-- including the rook's transfer when castling, before the turn passes.
local Std = require("lua.standard")
local Chess = require("chess")
local Turn = require("rules.turn")
local Choice = require("rules.choice")
local Clock = require("rules.clock")
local Movement = require("rules.movement")
local Transfer = require("rules.transfer")

local ValidateMove = Std.Procedure("ValidateMove", Choice.params, {
    Turn.requireActive,
    Turn.requireOwner,
    Movement.requireReachable,
    Choice.requireValid,
})

local proposal = Std.Command(Chess.Move.symbol.name, Choice.params, Std.Steps(
    Choice.remember,
    Clock.advance,
    Choice.performMovement,
    Transfer.land,
    Choice.applyPromotion,
    Movement.requireSafeKing,
    Turn.pass,
    Choice.record
))

local Move = Std.Admit(proposal, {Choice.validate(ValidateMove)})

return {
    admission = {definitions={ValidateMove}},
    execution = {
        definitions = {Move, Choice.Moved},
        rules = {Clock.onCapture},
    },
}
