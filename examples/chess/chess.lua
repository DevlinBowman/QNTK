-- Define the vocabulary a piece author can use. The board's numeric codes
-- remain the interchange format for positions, history and saved games.
local Std = require("lua.standard")
local optional,oneOf,many = Std.ParameterOptional,Std.ParameterOneOf,Std.ParameterMany
local P = require("rules.position")
local a = Std.Author
local step = require("rules.steps")
local Chess = {sprites={}}
Chess.Transfer = Std.Symbol("Operation","Transfer")
Chess.Capture = require("rules.capture")(Chess.Transfer)
local appearances = {}
for _,name in ipairs({"pawn","knight","bishop","rook","queen","king"}) do
    local sheet = Std.Symbol("Appearance",name,{path="assets/Chess Pieces/"..name..".png"})
    Chess.sprites[name] = sheet
    appearances[#appearances+1] = sheet
end

Chess.forward = Std.Symbol("Direction","Forward",{offset=Std.Space.Offset(0,1)})
Chess.OnStartingRank = Std.Executable("Condition","OnStartingRank",{
    build=function(_,ctx) return a.eq(ctx.rank,a.add(ctx.home,ctx.forward)) end,
})
Chess.Empty = Std.Executable("Condition","Empty",{
    build=function(_,ctx) return step.empty(ctx.square(ctx.file,ctx.rank)) end,
})
Chess.EnPassantVulnerability = Std.Executable("Grant","EnPassantVulnerability",{
    build=require("rules.pawn").grant,
})
Chess.ReachesFinalRank = Std.Symbol("Condition","ReachesFinalRank",{ranks={1,P.grid.height}})

Chess.grid = P.grid
Chess.Straights = Chess.grid:lines("Straights",{{P.file,P.rank},{P.rank,P.file}})
Chess.Diagonals = Chess.grid:lines("Diagonals",{{P.rising,P.rank},{P.falling,P.rank}})

local Move = Std.Action "Move" {}
Move.Advance = Move:define "Advance" {
    offset = optional(Std.ParameterOffset),
    direction = optional(oneOf {Chess.forward}),
    distance = optional(Std.ParameterInteger(1,2)),
    requires = optional(oneOf {Chess.OnStartingRank}),
    through = optional(oneOf {Chess.Empty}),
    grants = optional(oneOf {Chess.EnPassantVulnerability}),
    build = require("rules.advance"),
}
Move.Castle = Move:define "Castle" {
    build = require("rules.castling").build,
}
Move.Travel = Move:define "Travel" {
    build = function(_,context) return {allowed=context.attacks} end,
}
local attack = require("rules.attack_move")(Move,Chess.grid)
Move.Capture = attack("Capture",step.occupied)
Move.EnPassant = attack("EnPassant",require("rules.pawn").enPassant)
Chess.Move = Move

-- Resolve the Piece constructor when promotion choices are supplied,
-- after the mutually referenced Piece and Promote types are defined.
local function promoteTo(piece,path)
    return Chess.Piece.check(piece,path)
end

Chess.Promote = Std.Action "Promote" {
    when = oneOf {Chess.ReachesFinalRank},
    choices = many(promoteTo),
}
Chess.Piece = Std.Concept "Piece" {
    appearance = oneOf(appearances),
    movement = optional(many(Move.check)),
    chooseMovement = optional(oneOf {true}),
    attacks = Chess.grid.patterns,
    relative = optional(oneOf {true,false},false),
    promotion = optional(Chess.Promote.check),
}
Chess.roster = require("pieces.roster")(Chess)
require("pieces.standard")(Chess)
return Chess
