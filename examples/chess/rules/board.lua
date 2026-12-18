-- Use stable square identities throughout the rulebook. Players occupy IDs 1
-- and 2, followed by the 64 squares in algebraic order from a1 to h8.
local Position = require("rules.position")
local grid = Position.grid
local Castle = require("rules.castling")
local roster = require("chess").roster
local Board = setmetatable({pieceNames=roster.names},{__index=roster.codes})
Board.playerNames = {"White","Black"}
Board.width, Board.height = grid.width, grid.height
local seats = #Board.playerNames
Board.first, Board.last = seats + 1, seats + grid.width * grid.height

function Board.letter(kind) return roster.letters[kind] or "" end

function Board.square(file, rank) return seats + (rank - 1) * grid.width + file end

local function coordinates(square)
    local index = square - Board.first
    return index % grid.width, math.floor(index / grid.width)
end

function Board.name(square)
    local file,rank = coordinates(square)
    return string.char(97 + file) .. (1 + rank)
end

function Board.shade(square)
    local file,rank = coordinates(square)
    return (file + rank) % 2
end

function Board.id(name)
    return Board.square(name:byte(1)-96, tonumber(name:sub(2)))
end

local function cell(file, rank, piece, rights)
    local kind = piece=="." and 0 or assert(roster.symbols[piece:upper()],"unknown FEN piece "..piece)
    local side = kind == 0 and 0 or (piece == piece:upper() and 1 or 2)
    local id = Board.square(file,rank)
    return { id=id, cell=true, file=file, rank=rank,
        rising=file-rank, falling=file+rank, side=side, kind=kind,
        unit=kind~=0 and id or 0,
        virgin=kind==Board.king or (kind==Board.rook and Castle.right(file,side,rights)) }
end

Board.initial = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

-- Accept a trusted FEN starting position so tests can exercise short endgames.
function Board.position(fen)
    local placement, active, rights, target, quiet = (fen or Board.initial):match("^(%S+) ([wb]) (%S+) (%S+) (%d+)")
    local entities = {
        {id=Position.id, seat=1, turn=active=="w" and 1 or 2, quiet=tonumber(quiet),
            ep=target=="-" and Position.id or Board.id(target)},
        {id=2, seat=2},
    }
    local rows = {}
    for row in placement:gmatch("[^/]+") do
        rows[#rows+1] = row:gsub("%d", function(n) return ("."):rep(assert(tonumber(n))) end)
    end
    for rank=1,grid.height do
        local row = rows[grid.height+1-rank]
        assert(#row == grid.width, "invalid rank")
        for file=1,grid.width do entities[#entities+1] = cell(file,rank,row:sub(file,file),rights) end
    end
    return entities
end

return Board
