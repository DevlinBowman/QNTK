-- Algebraic notation belongs to chess. Strata's board owns the actual cells.
local C = require("chess")
local grid = C.grid
local Squares = {}
local base = string.byte("a") - 1

function Squares.file(column)
    return string.char(base + column)
end

function Squares.name(column, rank)
    return Squares.file(column) .. rank
end

function Squares.coordinates(name)
    if type(name) ~= "string" or not name:match("^[a-z][1-9]%d*$") then return end

    local column, rank = name:byte() - base, tonumber(name:sub(2))
    if column <= grid.width and rank <= grid.height then return column, rank end
end

function Squares.cell(session, actor, name)
    local column, rank = Squares.coordinates(name)
    if not column then return end

    return session:query(actor, C.Board.cellsAt, {column, rank})[1]
end

function Squares.read(session, cell)
    return Squares.name(session:get(cell, grid.x), session:get(cell, grid.y))
end

return Squares
