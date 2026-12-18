-- An opt-in piece can use an existing sprite and the standard Travel action.
-- Its board code and material policy are part of the same declaration.
local Offsets = require("lua.standard").Space.Offsets
local Chess = require("chess")
local Piece = Chess.roster.declarations()

return Piece "Scout" {
    code=7, letter="S", material="sufficient",
    appearance = Chess.sprites.knight,
    attacks = Offsets "ScoutJumps" {
        {0,1}, {0,-1}, {1,0}, {-1,0},
        {0,2}, {0,-2}, {2,0}, {-2,0},
    },
    movement = {Chess.Move.Travel {}},
}
