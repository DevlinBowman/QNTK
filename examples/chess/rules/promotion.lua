-- Require a declared replacement on a final rank. All other moves use
-- the existing zero code for keeping the moving piece.
local Q = require("qntk")
local a = require("lua.author")
local B = require("rules.board")
local promotion = require("chess").Pawn.promotion
local catalog = require("pieces.catalog")
local ranks = Q.Options(promotion and promotion.when.ranks or {})
local choices = Q.Options(promotion and promotion.choices or {},function(piece)
    local code = catalog.code(piece)
    assert(code~=B.pawn and code~=B.king,"Pawn.promotion invalid choice "..piece.name)
    return code
end)
local ordinary = {0}
local M = {}

assert(not promotion or #promotion.choices>0,"Pawn.promotion requires a choice")

function M.valid(pawn,rank,choice)
    if not promotion then return a.eq(choice,0) end
    local needed = a.both(pawn,ranks:test(rank))
    return a.either(a.both(needed,choices:test(choice)),a.both(a.negate(needed),a.eq(choice,0)))
end

function M.options(kind,rank)
    if kind==B.pawn and ranks:contains(rank) then return choices:values() end
    return ordinary
end

return M
