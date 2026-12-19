-- Both sides start with the same pieces, listed from file a to file h.
local home = {"Rook", "Knight", "Bishop", "Queen", "King", "Bishop", "Knight", "Rook"}
local pawns = {"Pawn", "Pawn", "Pawn", "Pawn", "Pawn", "Pawn", "Pawn", "Pawn"}

return {
    white = { [1] = home, [2] = pawns },
    black = { [8] = home, [7] = pawns },
}
