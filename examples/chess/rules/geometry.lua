-- Attack patterns apply even to pinned pieces. Every consumer, including
-- the player view and castling, refers to the same four query definitions.
local a = require("lua.author")
local D = require("lua.standard.definition")
local B = require("rules.board")
local Chess = require("chess")
local pieces = require("pieces.catalog").items()
local step = require("rules.steps")
local from,to = a.arg("source"),a.arg("target")
local side,enemy = a.arg("side"),a.var("enemy")
local king = a.nth(a.lookup_pair("kind",B.king,"side",side),1)
local patterns = Chess.grid:match {
    selector=a.get(from,"kind"),items=pieces,field="attacks",
    halfTurn=function(amount,piece) return step.orient(amount,piece.relative) end,
}

local Attacks = D.query("Attacks","source:ref target:ref","bool",
    a.both(a.negate(a.eq(from,to)),patterns))
local Threatened = D.query("Threatened","side:int target:ref","bool",
    a.any(a.lookup("side",a.sub(3,side)),"enemy",D.invoker(Attacks)(enemy,to)))
local InCheck = D.query("InCheck","side:int","bool",D.invoker(Threatened)(side,king))
local Square = D.query("Square","file:int rank:int","ref",
    a.nth(a.lookup_pair("file",a.arg("file"),"rank",a.arg("rank")),1))

return {
    Attacks=Attacks, Threatened=Threatened, InCheck=InCheck, Square=Square,
    definitions={Attacks,Threatened,InCheck,Square},
}
