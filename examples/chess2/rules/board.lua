-- Use the board's indexes in both directions. No square stores a copy of a piece.
local S = require("strata").Std
local C = require("chess")
local a,grid,zone = S.Author,C.grid,C.Board
local B = {from=grid.source,to=grid.target,state=a.ref(C.Position.state),pair="source:ref target:ref"}
B.turn = a.get(B.state,C.Turn)
B.next = C.players.next(B.turn)

B.units = zone.occupants

function B.square(x,y)
    return a.nth(zone.cellsAt(x,y),1)
end

function B.cell(unit)
    return a.nth(zone.cellsOf(unit),1)
end

function B.is(unit,piece)
    return a.eq(a.get(unit,C.kind),C.Piece:code(piece))
end

function B.occupied(square)
    return a.lt(0,a.count(B.units(square)))
end

B.unit = a.nth(B.units(B.from),1)
B.kind = a.get(B.unit,C.kind)
B.side = a.get(B.unit,C.side)
B.rank = a.get(B.from,grid.y)
B.file = a.get(B.from,grid.x)
B.forward = a.get(B.side,C.forward)
B.home = a.get(B.side,C.home)
B.last = a.sub(grid.height+1,B.home)
return B
