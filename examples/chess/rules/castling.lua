-- A lane supplies the FEN right, the king's path and the companion
-- rook transfer. Only the selected Castle can run that transfer.
local P = require("rules.position")
local a = require("lua.standard").Author
local empty = require("rules.steps").empty
local eq,get,both = a.eq,a.get,a.both
local Castle = {}
local lanes = {
    {right="K",rook=8,crossing=6,landing=7},
    {right="Q",rook=1,crossing=4,landing=3,clear={2}},
}

function Castle.right(file,side,rights)
    -- Keep v6's initial virgin bit for extra rooks. Only a lane's
    -- designated corner can actually supply its companion.
    local flag = lanes[1].right
    for _,lane in ipairs(lanes) do
        if lane.rook==file then flag = lane.right end
    end
    if side==2 then flag = flag:lower() end
    return rights:find(flag,1,true)~=nil
end

local function route(ctx,lane)
    local rook = ctx.square(lane.rook,ctx.rank)
    local middle = ctx.square(lane.crossing,ctx.rank)
    local clear = both(ctx.emptyTarget,empty(middle))
    for _,file in ipairs(lane.clear or {}) do
        clear = both(clear,empty(ctx.square(file,ctx.rank)))
    end
    local side = get(ctx.source,P.side)
    local friendly = eq(get(rook,P.side),side)
    local isRook = eq(get(rook,P.kind),ctx.kinds.rook)
    local valid = both(get(rook,P.virgin),both(friendly,isRook))
    local destination = eq(get(ctx.target,P.file),lane.landing)
    local safe = a.negate(ctx.threatened(side,middle))
    local fits = a.and_then(destination,both(both(clear,valid),safe))
    return fits,a.when(destination,{ctx.relocate(rook,middle,middle,a.var("step"))})
end

function Castle.build(_,ctx)
    local side = get(ctx.source,P.side)
    local home = both(eq(ctx.file,5),eq(ctx.rank,ctx.home))
    local king = both(eq(get(ctx.source,P.kind),ctx.kinds.king),get(ctx.source,P.virgin))
    local start = both(both(king,home),eq(ctx.targetRank,ctx.rank))
    local allowed,steps = nil,{}
    for i,lane in ipairs(lanes) do
        local fits,move = route(ctx,lane)
        allowed = allowed and a.either(allowed,fits) or fits
        steps[i] = move
    end
    local safe = a.negate(ctx.inCheck(side))
    return {allowed=a.and_then(start,a.and_then(safe,allowed)),steps=steps}
end

return Castle
