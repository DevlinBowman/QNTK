-- Define the vocabulary a piece author can use. The board's numeric codes
-- remain the interchange format for positions, history and saved games.
local S = require("lua.standard")
local P = S.Parameter
local a = require("lua.author")
local step = require("rules.steps")
local Symbols = S.Symbols
local define = Symbols.define
local Chess = {sprites={}}
Chess.Transfer = define("Operation","Transfer")
Chess.Capture = require("rules.capture")(Chess.Transfer)
local appearances = {}
for _,name in ipairs({"pawn","knight","bishop","rook","queen","king"}) do
    local sheet = define("Appearance",name,{path="assets/Chess Pieces/"..name..".png"})
    Chess.sprites[name] = sheet
    appearances[#appearances+1] = sheet
end

Chess.forward = define("Direction","Forward",{offset=S.Space.offset(0,1)})
Chess.OnStartingRank = Symbols.executable("Condition","OnStartingRank",{
    build=function(_,ctx) return a.eq(ctx.rank,a.add(ctx.home,ctx.forward)) end,
})
Chess.Empty = Symbols.executable("Condition","Empty",{
    build=function(_,ctx) return step.empty(ctx.square(ctx.file,ctx.rank)) end,
})
Chess.EnPassantVulnerability = Symbols.executable("Grant","EnPassantVulnerability",{
    build=require("rules.pawn").grant,
})
Chess.ReachesFinalRank = define("Condition","ReachesFinalRank",{ranks={1,8}})

Chess.grid = S.Space.matchGrid {
    source=a.arg("source"),target=a.arg("target"),x="file",y="rank",width=8,height=8,
    blocked=function(square) return a.lt(0,a.get(square,"kind")) end,
}
Chess.Straights = Chess.grid:lines("Straights",{{"file","rank"},{"rank","file"}})
Chess.Diagonals = Chess.grid:lines("Diagonals",{{"rising","rank"},{"falling","rank"}})

local Move = S.Action "Move" {}
Move.Advance = Move:define "Advance" {
    offset = P.optional(P.offset),
    direction = P.optional(P.oneOf {Chess.forward}),
    distance = P.optional(P.integer(1,2)),
    requires = P.optional(P.oneOf {Chess.OnStartingRank}),
    through = P.optional(P.oneOf {Chess.Empty}),
    grants = P.optional(P.oneOf {Chess.EnPassantVulnerability}),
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

Chess.Promote = S.Action "Promote" {
    when = P.oneOf {Chess.ReachesFinalRank},
    choices = P.many(promoteTo),
}
Chess.Piece = S.Concept "Piece" {
    appearance = P.oneOf(appearances),
    movement = P.optional(P.many(Move.check)),
    chooseMovement = P.optional(P.oneOf {true}),
    attacks = Chess.grid.patterns,
    relative = P.optional(P.oneOf {true,false},false),
    promotion = P.optional(Chess.Promote.check),
}
Chess.roster = require("pieces.roster")(Chess)
require("pieces.standard")(Chess)
return Chess
