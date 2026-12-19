-- Declare the Chess vocabulary. Piece data and rule implementations live
-- alongside the game and share these definitions.
local Std = require("lua.standard")
local optional,oneOf,many = Std.ParameterOptional,Std.ParameterOneOf,Std.ParameterMany
local step = require("rules.steps")
local pawn = require("rules.pawn")
local pieces = require("data.pieces")
local Chess = Std.Catalog()
local piece = require("rules.piece")(Chess,pieces)

Chess.grid = require("rules.grid")
Chess.Occupant = require("rules.occupant")
Chess.sprites = piece.sprites

Chess.Transfer = Std.Symbol("Operation","Transfer")
Chess.Capture = require("rules.capture")(Chess.Transfer)
Chess.OnStartingRank = Std.Executable("Condition","OnStartingRank",{build=step.onStartingRank})
Chess.EnPassantVulnerability = Std.Executable("Grant","EnPassantVulnerability",{build=pawn.grant})
Chess.ReachesFinalRank = Std.Symbol("Condition","ReachesFinalRank",{ranks={1,Chess.grid.height}})

local Move = Std.Action "Move" {}
Move.Advance = Move:define "Advance" {
    offset = Std.ParameterOffset,
    jump = optional(Std.ParameterRole("setup",oneOf {true,false})),
    requires = optional(oneOf {Chess.OnStartingRank}),
    grants = optional(oneOf {Chess.EnPassantVulnerability}),
    build = require("rules.advance"),
}
Move.Castle = Move:define "Castle" {
    build = require("rules.castling").build,
}
Move.Travel = Move:define "Travel" {
    pattern = Chess.grid.patterns,
    build = step.pattern(Chess.Occupant.empty),
}
Move.Attack = Move:define "Attack" {
    pattern = Chess.grid.patterns,
    build = step.pattern(Chess.Occupant.occupied),
}
Move.EnPassant = Move:define "EnPassant" {build=pawn.enPassant}
Chess.Move = Move

Chess.Promote = Std.Action "Promote" {
    when = oneOf {Chess.ReachesFinalRank},
    choices = many(piece.check),
}
Chess.Piece = Std.Thing(Chess,"Piece") {
    appearance = piece.appearance,
    movement = optional(many(Move.check)),
    chooseMovement = optional(oneOf {true}),
    relative = optional(oneOf {true,false},false),
    promotion = optional(Chess.Promote.check),
}
Chess.Piece:defineAll(pieces,piece.prepare)
return Chess
