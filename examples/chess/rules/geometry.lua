-- Pinned pieces still attack. Use the same patterns for captures,
-- danger inspection and the final king safety check.
local a = require("lua.author")
local D = require("lua.standard.definition")
local B = require("rules.board")
local Chess = require("chess")
local pieces = require("pieces.catalog").items()
local step = require("rules.steps")
local from,to = a.arg("source"),a.arg("target")
local attacks = Chess.grid:match {
    selector=a.get(from,"kind"),items=pieces,field="attacks",
    halfTurn=function(amount,piece) return step.orient(amount,piece.relative) end,
}

local side, enemy = a.arg("side"), a.var("enemy")
local king = a.nth(a.lookup_pair("kind",B.king,"side",side),1)
local attacked = a.any(a.lookup("side",a.sub(3,side)),"enemy",a.invoke("Attacks",enemy,to))

return {
    D.query("Attacks","source:ref target:ref","bool",a.both(a.negate(a.eq(from,to)),attacks)),
    D.query("Threatened","side:int target:ref","bool",attacked),
    D.query("InCheck","side:int","bool",a.invoke("Threatened",side,king)),
    D.query("Square","file:int rank:int","ref",
        a.nth(a.lookup_pair("file",a.arg("file"),"rank",a.arg("rank")),1)),
}
