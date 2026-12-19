-- Use stable square identities throughout the rulebook. Players occupy IDs 1
-- and 2, followed by the 64 squares in algebraic order from a1 to h8.
local Std = require("lua.standard")
local Chess = require("chess")
local grid = Chess.grid
local Turn = require("rules.turn")
local Clock = require("rules.clock")
local Pawn = require("rules.pawn")
local notation = require("rules.notation")
local Board = {pieceNames={}}
local a = Std.Author
Board.Square = Std.Query("Square",grid.x..":int "..grid.y..":int","ref",
    a.nth(grid.zone.cellsAt(a.arg(grid.x),a.arg(grid.y)),1))
Board.library = {definitions={Board.Square}}

local letters = {}
for code,piece in ipairs(Chess.Piece:items()) do
    local name,letter = piece.name:lower(),notation.letter(piece.name)
    Board[name],Board.pieceNames[code] = code,name
    letters[code] = letter
end
Board.playerNames = {"White","Black"}
Board.width, Board.height = grid.width, grid.height
local seats = #Board.playerNames
Board.first, Board.last = seats + 1, seats + grid.width * grid.height

function Board.letter(kind) return letters[kind] or "" end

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

local function occupant(position,cell)
    local file,rank = cell[grid.x],cell[grid.y]
    local white = position.white[rank] and position.white[rank][file]
    local black = position.black[rank] and position.black[rank][file]
    assert(not (white and black),"two pieces on "..Board.name(cell.id))
    local name = white or black
    if not name then return end
    local kind = Chess.Piece:code(Chess[name])
    local moved = position.moved and position.moved[rank]
    local virgin = (kind==Board.king or kind==Board.rook) and not (moved and moved[file])
    return Chess.Occupant.initial(cell,kind,white and 1 or 2,virgin)
end

Board.initial = require("data.opening")

function Board.position(position)
    position = position or Board.initial
    if type(position)=="string" then position=require("import.fen")(position) end
    local entities = {
        {id=Turn.stateId, [Turn.seat]=1, [Turn.active]=position.turn or 1,
            [Clock.quiet]=position.quiet or 0,
            [Pawn.target]=position.enPassant and Board.id(position.enPassant) or Turn.stateId},
        {id=2, [Turn.seat]=2},
    }
    grid:populate(entities)
    for id=Board.first,Board.last do
        local unit = occupant(position,entities[id])
        if unit then
            unit.id = #entities+1
            entities[unit.id] = unit
        end
    end
    return entities
end

return Board
