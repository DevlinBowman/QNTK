-- Link the definitions once. Each starting position instantiates a new board.
local S = require("strata").Std
local C = require("chess")
require("setup")
local moves = require("rules.move")
local endings = require("rules.endings")
C.definitions:declare(C)
C:declareAll(C)
local book = S.Compose(C.grid,C.definitions:library(),moves,endings)

local B = require("rules.board")
local source = {selector=B.kind,orientation=B.forward}
C.moves = C.grid:search(book,C.Legality.command,source)
C.attacks = C.grid:search(book,C.Range,source)

return function(position)
    return C:compile(S.Compose({entities=C.Setup:build(position)},book))
end
