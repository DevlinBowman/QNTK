-- An opt-in variant reuses the knight artwork. Scouts jump one or two
-- squares orthogonally and count as sufficient material in this variant.
local Chess = require("chess")
local jumps = require("lua.standard").Space.offsets "ScoutJumps" {
    {0,1},{0,-1},{1,0},{-1,0},{0,2},{0,-2},{2,0},{-2,0},
}
return Chess.roster.register(Chess.Piece "Scout" {
    appearance=Chess.sprites.knight,attacks=jumps,movement={Chess.Move.Travel {}},
},7,"S","sufficient")
