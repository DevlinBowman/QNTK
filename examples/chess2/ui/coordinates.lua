-- Bind sprite and input lookups to the actual square and piece identities.
local C = require("chess")
local Squares = require("squares")
local B = {
    width = C.grid.width, height = C.grid.height, file = Squares.file,
    playerNames = {"White", "Black"}, pieceNames = {},
}
local ids, names, letters = {}, {}, {}
B.entityNames = setmetatable(names, {__index = B.playerNames})

function B.bind(session)
    local cells = session:query(C.Setup.first, C.Board.cells, {})
    B.first, B.last = cells[1], cells[#cells]
    for _, id in ipairs(cells) do
        local name = Squares.read(session, id)
        assert(not ids[name] or ids[name] == id, "changed square identity")
        ids[name], names[id] = id, name
    end
end

for code, piece in ipairs(C.Piece:items()) do
    local name = piece.name:lower()
    B[name], B.pieceNames[code] = code, name
    letters[code] = piece == C.Knight and "N" or piece.name:sub(1, 1)
end

function B.id(name) return assert(ids[name]) end
function B.name(id) return assert(names[id]) end
function B.letter(kind) return letters[kind] or "" end
function B.square(file, rank) return B.id(Squares.name(file, rank)) end
return B
