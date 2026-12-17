-- Frozen v2 reader from 45876de. Used only to restore saves before migration.
-- Rotate a local displacement by half a turn for Black. Board-relative
-- patterns use their offsets directly and never need a side.
local a = require("lua.author")
local side = a.get(a.arg("source"),"side")
local M = {}

function M.orient(amount,relative)
    if not relative or amount==0 then return amount end
    return a.sub(3*amount,a.mul(2*amount,side))
end

-- Side one advances toward increasing ranks and side two toward decreasing ranks.
function M.rankStep()
    return M.orient(1,true)
end

function M.empty(cell)
    return a.eq(a.get(cell,"kind"),0)
end

return M
