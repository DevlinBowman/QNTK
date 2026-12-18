-- Declare all six pieces together. Only the pawn uses side-relative offsets.
-- Rooks, bishops and queens use sliding lines that stop at blockers.
local S = require("lua.standard")

local function constructor(Chess,configure)
    return function(name,code,letter,material)
        return function(spec)
            if configure then
                configure(name,spec)
                Chess[name] = Chess.Piece(name)(spec)
            else
                Chess.roster.register(Chess.Piece(name)(spec),code,letter,material)
            end
        end
    end
end

return function(Chess,configure)
    local Move,sprites = Chess.Move,Chess.sprites
    local Piece = constructor(Chess,configure)
    local captures = S.Space.offsets "PawnCaptures" {{-1,1}, {1,1}}
    local jumps = S.Space.offsets "KnightJumps" {
        {-2,1}, {-1,2}, {1,2}, {2,1},
        {-2,-1}, {-1,-2}, {1,-2}, {2,-1},
    }
    local adjacent = S.Space.offsets "Adjacent" {
        {-1, 1}, {0, 1}, {1, 1},
        {-1, 0},         {1, 0},
        {-1,-1}, {0,-1}, {1,-1},
    }

    Piece("Knight",2,"N","knight") {appearance=sprites.knight, attacks=jumps}
    Piece("Bishop",3,"B","bishop") {appearance=sprites.bishop, attacks=Chess.Diagonals}
    Piece("Rook",4,"R","sufficient") {appearance=sprites.rook, attacks=Chess.Straights}
    Piece("Queen",5,"Q","sufficient") {appearance=sprites.queen, attacks={Chess.Straights,Chess.Diagonals}}
    Piece("King",6,"K","king") {
        appearance=sprites.king, attacks=adjacent,
        movement={Move.Travel {},Move.Castle {}},
    }

    Piece("Pawn",1,"P","sufficient") {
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
