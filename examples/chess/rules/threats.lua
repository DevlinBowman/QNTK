-- A pinned piece still attacks its squares. Check and castling use
-- those threats even when moving the attacker would expose its king.
local Std = require("lua.standard")
local a = Std.Author
local Chess = require("chess")
local Board = require("rules.board")
local step = require("rules.steps")
local grid,occupant = Chess.grid,Chess.Occupant

local from,to = grid.source,grid.target
local patterns = {}
for code,piece in ipairs(Chess.Piece:items()) do
    local attacks = {}
    for _,ability in ipairs(piece.movement or {}) do
        if ability.definition==Chess.Move.Attack.symbol then
            for _,pattern in ipairs(ability.pattern) do attacks[#attacks+1] = pattern end
        end
    end
    patterns[code] = {attacks=attacks,relative=piece.relative}
end
local pattern = grid:match {
    selector=a.get(occupant.at(from),occupant.kind), items=patterns, field="attacks",
    halfTurn=function(amount,piece) return step.orient(amount,piece.relative) end,
}
local Attacks = Std.Query("Attacks","source:ref target:ref","bool",
    a.and_then(a.both(occupant.occupied(from),a.negate(a.eq(from,to))),pattern))

local attacks = Std.Invoker(Attacks)
local side = a.arg("side")
local enemies = a.lookup_pair(grid.zone.field,true,occupant.side,a.sub(3,side))
local function cell(unit)
    local cells = Std.At(a.get(unit,grid.x),a.get(unit,grid.y),{zone=grid.zone,result=grid.zone.cell})
    return a.nth(cells,1)
end
local Threatened = Std.Query("Threatened","side:int target:ref","bool",
    a.any(enemies,"enemy",attacks(cell(a.var("enemy")),to)))

local threatened = Std.Invoker(Threatened)
local king = a.nth(a.lookup_pair(occupant.kind,Board.king,occupant.side,side),1)
local InCheck = Std.Query("InCheck","side:int","bool",threatened(side,cell(king)))

return {
    Attacks=Attacks, Threatened=Threatened, InCheck=InCheck,
    attacks=attacks, threatened=threatened, inCheck=Std.Invoker(InCheck),
    definitions={Attacks,Threatened,InCheck},
}
