-- Restore the frozen chess-v3 rulebook solely for verified migration.
-- Use stable square identities throughout the rulebook. Players occupy IDs 1
-- and 2, followed by the 64 squares in algebraic order from a1 to h8.
local Board = { pawn=1, knight=2, bishop=3, rook=4, queen=5, king=6 }
local letters = "PNBRQK"
Board.playerNames = {"White","Black"}
Board.pieceNames = {"pawn","knight","bishop","rook","queen","king"}

function Board.letter(kind) return letters:sub(kind,kind) end

function Board.square(file, rank) return 2 + (rank - 1) * 8 + file end

function Board.name(square)
    return string.char(97 + (square-3)%8) .. (1 + math.floor((square-3)/8))
end

function Board.id(name)
    return Board.square(name:byte(1)-96, tonumber(name:sub(2)))
end

local function cell(file, rank, piece, rights)
    local kind = letters:find(piece:upper(), 1, true) or 0
    local side = kind == 0 and 0 or (piece == piece:upper() and 1 or 2)
    local flag = file == 1 and "Q" or "K"
    if side == 2 then flag = flag:lower() end
    return { id=Board.square(file,rank), cell=true, file=file, rank=rank,
        rising=file-rank, falling=file+rank, side=side, kind=kind,
        unit=kind~=0 and Board.square(file,rank) or 0,
        virgin=kind==Board.king or (kind==Board.rook and rights:find(flag,1,true)~=nil) }
end

Board.initial = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

-- Accept a trusted FEN starting position so tests can exercise short endgames.
function Board.position(fen)
    local grid, active, rights, target, quiet = (fen or Board.initial):match("^(%S+) ([wb]) (%S+) (%S+) (%d+)")
    local entities = {
        {id=1, seat=1, turn=active=="w" and 1 or 2, quiet=tonumber(quiet),
            ep=target=="-" and 1 or Board.id(target)},
        {id=2, seat=2},
    }
    local rows = {}
    for row in grid:gmatch("[^/]+") do
        rows[#rows+1] = row:gsub("%d", function(n) return ("."):rep(assert(tonumber(n))) end)
    end
    for rank=1,8 do
        local row = rows[9-rank]
        assert(#row == 8, "invalid rank")
        for file=1,8 do entities[#entities+1] = cell(file,rank,row:sub(file,file),rights) end
    end
    return entities
end

Board.fields = {
    {"seat","int",0}, {"turn","int",1}, {"quiet","int",0}, {"ep","ref",1},
    {"unit","int",0}, {"grant","event",0},
    {"cell","bool",false}, {"file","int",0}, {"rank","int",0},
    {"rising","int",0}, {"falling","int",0}, {"kind","int",0},
    {"side","int",0}, {"virgin","bool",false},
}
return Board
