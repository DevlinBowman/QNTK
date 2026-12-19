-- Link the definitions once. Each starting position instantiates a new board.
local S = require("strata").Std
local C = require("chess")
require("setup")
local moves = require("rules.move")
C.definitions:declare(C)
C:declareAll(C)
local book = S.Compose(C.grid,C.definitions:library(),moves)

local B = require("rules.board")
local function search(query,operation)
    return C.grid:search(book,operation,{
        query=query,selector=B.kind,orientation=B.forward,items=C.Piece:items(),
        when=B.occupied(B.from),
    })
end
book = S.Compose(book,{definitions={
    search(C.moves,C.Legality.requires),search(C.attacks,C.Range),
}})

-- Keep the game's own queries and transitions. Let the standard history
-- planner release temporary lookups used to implement those definitions.
local retain = {[C.Board.moved]="match",[C.Board.departed]="match"}
for _,concept in pairs(C) do
    if S.SymbolsIs(concept,"Query") then retain[concept.name]="match" end
end
book.history = {mode="replay",retain=retain}

return function(position)
    return C:compile(S.Compose({entities=C.Setup:build(position)},book))
end
