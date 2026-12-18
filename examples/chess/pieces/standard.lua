-- These are the six standard pieces. Movement defaults to the attack
-- pattern unless the piece declares its own alternatives.
local Offsets = require("lua.standard").Space.Offsets

return function(Chess,configure)
    local Piece = Chess.roster.declarations(configure)
    local Move = Chess.Move
    local sprites = Chess.sprites

    Piece "Knight" {
        code=2, letter="N", material="knight",
        appearance = sprites.knight,
        attacks = Offsets "KnightJumps" {
            {-2,1}, {-1,2}, {1,2}, {2,1},
            {-2,-1}, {-1,-2}, {1,-2}, {2,-1},
        },
    }

    Piece "Bishop" {
        code=3, letter="B", material="bishop",
        appearance = sprites.bishop,
        attacks = Chess.Diagonals,
    }

    Piece "Rook" {
        code=4, letter="R", material="sufficient",
        appearance = sprites.rook,
        attacks = Chess.Straights,
    }

    Piece "Queen" {
        code=5, letter="Q", material="sufficient",
        appearance = sprites.queen,
        attacks = {Chess.Straights, Chess.Diagonals},
    }

    Piece "King" {
        code=6, letter="K", material="king",
        appearance = sprites.king,
        attacks = Offsets "Adjacent" {
            {-1, 1}, {0, 1}, {1, 1},
            {-1, 0},         {1, 0},
            {-1,-1}, {0,-1}, {1,-1},
        },
        movement = {Move.Travel {}, Move.Castle {}},
    }

    local diagonals = Offsets "PawnCaptures" {{-1,1}, {1,1}}
    Piece "Pawn" {
        code=1, letter="P", material="sufficient",
        appearance = sprites.pawn,
        relative = true,
        attacks = diagonals,
        movement = {
            Move.Advance {offset={0,1}},
            Move.Advance {
                offset = {0,2},
                requires = Chess.OnStartingRank,
                through = Chess.Empty,
                grants = Chess.EnPassantVulnerability,
            },
            Move.Capture {pattern=diagonals},
            Move.EnPassant {pattern=diagonals},
        },
        promotion = Chess.Promote {
            when = Chess.ReachesFinalRank,
            choices = {Chess.Queen, Chess.Rook, Chess.Bishop, Chess.Knight},
        },
    }
end
