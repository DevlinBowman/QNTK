-- Attack patterns apply even to pinned pieces. The move, check, castling
-- and player view all refer to the same four queries.
local Std = require("lua.standard")
local a = Std.Author
local P = require("rules.position")
local Board = require("rules.board")
local pieces = require("pieces.catalog").items()
local step = require("rules.steps")
local from,to = P.grid.source,P.grid.target
local side,enemy = a.arg("side"),a.var("enemy")
local king = a.nth(a.lookup_pair(P.kind,Board.king,P.side,side),1)
local patterns = P.grid:match {
    selector=a.get(from,P.kind),items=pieces,field="attacks",
    halfTurn=function(amount,piece) return step.orient(amount,piece.relative) end,
}

local Attacks = Std.Query("Attacks","source:ref target:ref","bool",
    a.both(a.negate(a.eq(from,to)),patterns))
local attacks = Std.Invoker(Attacks)
local Threatened = Std.Query("Threatened","side:int target:ref","bool",
    a.any(a.lookup(P.side,a.sub(3,side)),"enemy",attacks(enemy,to)))
local threatened = Std.Invoker(Threatened)
local InCheck = Std.Query("InCheck","side:int","bool",threatened(side,king))
local Square = Std.Query("Square","file:int rank:int","ref",
    a.nth(a.lookup_pair(P.file,a.arg("file"),P.rank,a.arg("rank")),1))

return {
    Attacks=Attacks, InCheck=InCheck,
    attacks=attacks, threatened=threatened, inCheck=Std.Invoker(InCheck), square=Std.Invoker(Square),
    definitions={Attacks,Threatened,InCheck,Square},
}
