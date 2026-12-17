-- Frozen v2 reader from 45876de. Used only to restore saves before migration.
-- Bind the authored pieces to existing board codes at the position
-- boundary. Promotion, attack queries and rendering share these references.
local Chess = require("migrations.v2.chess")
local B = require("migrations.v2.board")
local catalog = Chess.Piece:catalog {
    [B.pawn]=Chess.Pawn,
    [B.knight]=Chess.Knight,
    [B.bishop]=Chess.Bishop,
    [B.rook]=Chess.Rook,
    [B.queen]=Chess.Queen,
    [B.king]=Chess.King,
}

for code,piece in ipairs(catalog.items()) do
    if code~=B.pawn then
        assert(not piece.movement and not piece.promotion,piece.name.." uses its attack pattern for movement")
    end
end

-- Publish even unused pieces in the same book as their composed applications.
catalog.graph = require("lua.standard.symbols").catalog()
catalog.graph:declareAll(catalog.items())
return catalog
