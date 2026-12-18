-- Restore the frozen chess-v3 rulebook solely for verified migration.
-- The fifty-move clock resets on a pawn move or capture. Reusing a
-- pawn's advance on another piece does not transfer this rule.
local a = require("lua.author")
local catalog = require("migrations.v3.catalog")
local pawn = catalog.code(require("migrations.v3.chess").Pawn)

return function(board,source,target)
    local reset = a.either(a.eq(a.get(source,"kind"),pawn),a.lt(0,a.get(target,"kind")))
    return a.when(reset,{a.set(board,"quiet",0)})
end
