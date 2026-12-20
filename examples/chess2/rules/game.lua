-- Install the game's declarations and derive each spatial search from
-- its predicate. Only the initial entities change between puzzles.
local S = require("strata").Std
local C = require("chess")
local B = require("rules.board")
require("setup")
local moves = require("rules.move")

C.definitions:declare(C)
C:declareAll(C)
local book = S.Compose(C.grid, C.definitions:library(), moves)

local function search(query)
    return C.grid:search(book, query.predicate, {
        query = query, selector = B.kind, orientation = B.forward,
        items = C.Piece:items(), when = B.occupied(B.from),
    })
end

book = S.Compose(book, {definitions = {search(C.moves), search(C.attacks)}})

-- Preserve the game's own queries and public occurrences for inspection.
-- Temporary helpers remain subject to Strata's history planner.
local retain = {}
for _, concept in pairs(C) do
    if S.SymbolsIs(concept, "Query") then retain[concept.name] = "match" end
end
for _, definition in ipairs(book.definitions) do
    if definition.context and definition.kind == "fact" then retain[definition.name] = "match" end
end
book.history = {mode = "replay", retain = retain}

return function(position)
    return C:compile(S.Compose({entities = C.Setup:build(position)}, book))
end
