-- Restore the frozen chess-v3 rulebook solely for verified migration.
-- The same castling route supplies its eligibility and companion transfer.
-- Only a selected Castle runs these steps.
local a = require("lua.author")
local B = require("migrations.v3.board")
local empty = require("migrations.v3.steps").empty
local eq,get,both = a.eq,a.get,a.both

local function route(ctx,file,corner,crossing)
    local rook = a.invoke("Square",corner,ctx.rank)
    local middle = a.invoke("Square",crossing,ctx.rank)
    local clear = both(ctx.emptyTarget,empty(middle))
    if file==3 then clear = both(clear,empty(a.invoke("Square",2,ctx.rank))) end
    local side = get(ctx.source,"side")
    local valid = both(get(rook,"virgin"),both(eq(get(rook,"side"),side),eq(get(rook,"kind"),B.rook)))
    local destination = eq(get(ctx.target,"file"),file)
    local safe = a.negate(a.invoke("Threatened",side,middle))
    local fits = a.and_then(destination,both(both(clear,valid),safe))
    return fits,a.when(destination,{a.invoke("Transfer",rook,middle)})
end

return function(_,ctx)
    local side = get(ctx.source,"side")
    local home = both(eq(ctx.file,5),eq(ctx.rank,ctx.home))
    local king = both(eq(get(ctx.source,"kind"),B.king),get(ctx.source,"virgin"))
    local start = both(both(king,home),eq(ctx.targetRank,ctx.rank))
    local right,towardRight = route(ctx,7,8,6)
    local left,towardLeft = route(ctx,3,1,4)
    local safe = a.negate(a.invoke("InCheck",side))
    return {
        allowed=a.and_then(start,a.and_then(safe,a.either(right,left))),
        steps={towardRight,towardLeft},
    }
end
