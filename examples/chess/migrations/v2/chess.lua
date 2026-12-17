-- Frozen v2 reader from 45876de. Used only to restore saves before migration.
-- Define the vocabulary a piece author can use. The board's numeric codes
-- remain the interchange format for positions, history and saved games.
local Q = require("qntk")
local P = Q.Parameter
local a = require("lua.author")
local step = require("migrations.v2.steps")
local Symbols = require("lua.standard.symbols")
local define = Symbols.define
local B = require("migrations.v2.board")
local Chess = {sprites={}}
local appearances = {}
for _,name in ipairs(B.pieceNames) do
    local sheet = define("Appearance",name,{path="assets/Chess Pieces/"..name..".png"})
    Chess.sprites[name] = sheet
    appearances[#appearances+1] = sheet
end

Chess.forward = define("Direction","Forward",{offset=Q.Offset(0,1)})
Chess.OnStartingRank = Symbols.executable("Condition","OnStartingRank",{
    build=function(_,ctx) return a.eq(ctx.rank,a.add(ctx.home,ctx.forward)) end,
})
Chess.Empty = Symbols.executable("Condition","Empty",{
    build=function(_,ctx) return step.empty(a.invoke("Square",ctx.file,ctx.nextRank)) end,
})
Chess.EnPassantVulnerability = Symbols.executable("Grant","EnPassantVulnerability",{
    build=function(_,ctx) return a.invoke("Square",ctx.file,ctx.nextRank) end,
})
Chess.ReachesFinalRank = define("Condition","ReachesFinalRank",{ranks={1,8}})

Chess.grid = Q.Grid {
    source=a.arg("source"),target=a.arg("target"),x="file",y="rank",width=8,height=8,
    blocked=function(square) return a.lt(0,a.get(square,"kind")) end,
}
Chess.Straights = Chess.grid:lines("Straights",{{"file","rank"},{"rank","file"}})
Chess.Diagonals = Chess.grid:lines("Diagonals",{{"rising","rank"},{"falling","rank"}})

local Move = Q.Action "Move" {}
Move.Advance = Move:define "Advance" {
    offset = P.optional(P.offset),
    direction = P.optional(P.oneOf {Chess.forward}),
    -- v2 recorded no literal slot for an optional distance.
    distance = P.optional(function(n,path) return P.integer(1,2)(n,path) end),
    requires = P.optional(P.oneOf {Chess.OnStartingRank}),
    through = P.optional(P.oneOf {Chess.Empty}),
    grants = P.optional(P.oneOf {Chess.EnPassantVulnerability}),
    build = require("migrations.v2.advance"),
}
Move.Capture = Move:define "Capture" {
    pattern = Chess.grid.offsets,
    build = function(_,context)
        return {capture=a.negate(step.empty(context.target))}
    end,
}
Move.EnPassant = Move:define "EnPassant" {
    pattern = Chess.grid.offsets,
    build = function(_,context)
        local victim = a.invoke("Square",a.get(context.target,"file"),context.rank)
        local opposite = a.eq(a.get(victim,"side"),a.sub(3,a.get(context.source,"side")))
        local eligible = a.both(a.eq(a.get(victim,"kind"),B.pawn),opposite)
        local behind = a.eq(context.targetRank,a.add(context.rank,step.rankStep()))
        local offered = a.both(step.empty(context.target),a.eq(a.get(a.ref(1),"ep"),context.target))
        return {capture=a.both(offered,a.both(behind,eligible)),victim=victim}
    end,
}
Chess.Move = Move

-- Resolve the Piece constructor when promotion choices are supplied,
-- after the mutually referenced Piece and Promote types are defined.
local function promoteTo(piece,path)
    return Chess.Piece.check(piece,path)
end

Chess.Promote = Q.Action "Promote" {
    when = P.oneOf {Chess.ReachesFinalRank},
    choices = P.many(promoteTo),
}
Chess.Piece = Q.Concept "Piece" {
    appearance = P.oneOf(appearances),
    movement = P.optional(P.many(Move.check)),
    attacks = Chess.grid.patterns,
    relative = P.optional(P.oneOf {true,false},false),
    promotion = P.optional(Chess.Promote.check),
}
require("migrations.v2.standard")(Chess)
return Chess
