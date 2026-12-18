-- Restore the frozen chess-v3 rulebook solely for verified migration.
-- Bind the authored pieces to existing board codes at the position
-- boundary. Promotion, attack queries and rendering share these references.
local Chess = require("migrations.v3.chess")
local B = require("migrations.v3.board")
local catalog = Chess.Piece:catalog {
    [B.pawn]=Chess.Pawn,
    [B.knight]=Chess.Knight,
    [B.bishop]=Chess.Bishop,
    [B.rook]=Chess.Rook,
    [B.queen]=Chess.Queen,
    [B.king]=Chess.King,
}

-- Publish even unused pieces in the same book as their composed applications.
catalog.graph = require("lua.standard.symbols").catalog()
catalog.graph:declareAll(catalog.items())
return catalog
