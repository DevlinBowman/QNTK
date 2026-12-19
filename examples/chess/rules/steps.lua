-- Rotate a local displacement by half a turn for Black. Board-relative
-- patterns use their offsets directly and never need a side.
local Grid = require("rules.grid")
local Occupant = require("rules.occupant")
local a = require("lua.standard").Author
local side = a.get(Occupant.at(Grid.source),Occupant.side)
local M = {}

function M.orient(amount,relative)
    if not relative or amount==0 then return amount end
    return a.sub(3*amount,a.mul(2*amount,side))
end

-- Side one advances toward increasing ranks and side two toward decreasing ranks.
function M.rankStep()
    return M.orient(1,true)
end

function M.onStartingRank(_,ctx)
    return a.eq(ctx.rank,a.add(ctx.home,ctx.forward))
end

-- Each ability evaluates only its own declared grid patterns.
function M.pattern(accepts)
    return function(use,ctx,derive)
        local function match(pattern)
            return Grid:match {
                items={{patterns={pattern}}}, selector=1, field="patterns", halfTurn=ctx.orient,
            }
        end
        local fits = false
        for i in ipairs(use.pattern) do
            fits = a.either(fits,derive("pattern."..i,match))
        end
        return {allowed=a.and_then(fits,accepts(ctx.target))}
    end
end

return M
