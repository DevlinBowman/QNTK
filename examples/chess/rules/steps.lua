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

function M.occupied(cell)
    return a.lt(0,a.get(cell,"unit"))
end

function M.empty(cell)
    return a.negate(M.occupied(cell))
end

return M
