-- Restore the frozen chess-v3 rulebook solely for verified migration.
-- Declare all six pieces together. Only the pawn uses side-relative offsets.
-- Rooks, bishops and queens use sliding lines that stop at blockers.
local Q = require("qntk")

return function(Chess,configure)
    local Move,sprites = Chess.Move,Chess.sprites
    local function Piece(name)
        return function(spec)
            if configure then configure(name,spec) end
            return Chess.Piece(name)(spec)
        end
    end
    local captures = Q.Offsets "PawnCaptures" {{-1,1}, {1,1}}
    local jumps = Q.Offsets "KnightJumps" {
        {-2,1}, {-1,2}, {1,2}, {2,1},
        {-2,-1}, {-1,-2}, {1,-2}, {2,-1},
    }
    local adjacent = Q.Offsets "Adjacent" {
        {-1, 1}, {0, 1}, {1, 1},
        {-1, 0},         {1, 0},
        {-1,-1}, {0,-1}, {1,-1},
    }

    Chess.Knight = Piece "Knight" {appearance=sprites.knight, attacks=jumps}
    Chess.Bishop = Piece "Bishop" {appearance=sprites.bishop, attacks=Chess.Diagonals}
    Chess.Rook = Piece "Rook" {appearance=sprites.rook, attacks=Chess.Straights}
    Chess.Queen = Piece "Queen" {appearance=sprites.queen, attacks={Chess.Straights,Chess.Diagonals}}
    Chess.King = Piece "King" {
        appearance=sprites.king, attacks=adjacent,
        movement={Move.Travel {},Move.Castle {}},
    }

    Chess.Pawn = Piece "Pawn" {
        appearance = sprites.pawn,
        relative = true,
        movement = {
            Move.Advance {offset={0,1}},
            Move.Advance {
                offset = {0,2},
                requires = Chess.OnStartingRank,
                through = Chess.Empty,
                grants = Chess.EnPassantVulnerability,
            },
            Move.Capture {pattern=captures},
            Move.EnPassant {pattern=captures},
        },
        attacks = captures,
        promotion = Chess.Promote {
            when = Chess.ReachesFinalRank,
            choices = {Chess.Queen, Chess.Rook, Chess.Bishop, Chess.Knight},
        },
    }
end
