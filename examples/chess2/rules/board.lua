-- Give the rulebook one view of the source, destination and current player.
-- The zone owns membership and the coordinates of each unit.
local S = require("strata").Std
local C = require("chess")
local a = S.Author
local grid, zone = C.grid, C.Board
local B = {
    from = grid.source, to = grid.target, pair = "source:ref target:ref",
    state = a.ref(C.Position.state), units = C.Occupancy,
}

function B.square(x, y)
    return a.nth(zone.cellsAt(x, y), 1)
end

function B.cell(unit)
    return a.nth(zone.cellsOf(unit), 1)
end

function B.occupant(square)
    return a.nth(B.units(square), 1)
end

function B.occupied(square)
    return a.lt(0, a.count(B.units(square)))
end

function B.is(unit, piece)
    return a.eq(a.get(unit, C.kind), C.Piece:code(piece))
end

B.turn = a.get(B.state, C.Position.turn)
B.next = C.players.next(B.turn)
B.passed = a.get(B.state, C.EnPassant.reply)
B.unit = B.occupant(B.from)
B.kind = a.get(B.unit, C.kind)
B.side = a.get(B.unit, C.side)
B.rank = a.get(B.from, grid.y)
B.file = a.get(B.from, grid.x)
B.targetFile = a.get(B.to, grid.x)
B.targetRank = a.get(B.to, grid.y)
B.forward = a.get(B.side, C.forward)
B.home = a.get(B.side, C.home)
B.last = a.sub(grid.height + 1, B.home)
return B
