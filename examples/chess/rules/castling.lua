-- The king crosses one safe square and lands two files away. The rook
-- takes the crossing square. Move checks the final board for check.
local a = require("lua.standard").Author
local Occupant = require("rules.occupant")
local kingFile = 5

local function eligibleKing(ctx)
    local home = a.both(a.eq(ctx.file,kingFile),a.eq(ctx.rank,ctx.home))
    local king = a.eq(a.get(Occupant.at(ctx.source),Occupant.kind),ctx.kinds.king)
    local unmoved = a.both(king,a.get(Occupant.at(ctx.source),Occupant.virgin))
    return a.both(a.both(unmoved,home),a.eq(ctx.targetRank,ctx.rank))
end

local function eligibleRook(ctx,rook,side)
    local friendly = a.eq(a.get(Occupant.at(rook),Occupant.side),side)
    local isRook = a.eq(a.get(Occupant.at(rook),Occupant.kind),ctx.kinds.rook)
    local eligible = a.both(a.get(Occupant.at(rook),Occupant.virgin),a.both(friendly,isRook))
    return a.and_then(Occupant.occupied(rook),eligible)
end

local function flank(ctx,side,corner)
    local direction = corner>kingFile and 1 or -1
    local crossing = ctx.square(kingFile+direction,ctx.rank)
    local landing = kingFile+2*direction
    local rook = ctx.square(corner,ctx.rank)
    local clear = a.both(ctx.emptyTarget,Occupant.empty(crossing))
    for dx in ctx.grid:between({corner-landing,0}) do
        clear = a.both(clear,Occupant.empty(ctx.square(landing+dx,ctx.rank)))
    end

    local selected = a.eq(a.get(ctx.target,ctx.grid.x),landing)
    local ready = a.both(clear,eligibleRook(ctx,rook,side))
    local safe = a.negate(ctx.threatened(side,crossing))
    local move = ctx.relocate(rook,crossing,crossing,a.var("step"))
    return a.and_then(selected,a.both(ready,safe)),a.when(selected,{move})
end

local function build(_,ctx)
    local side = a.get(Occupant.at(ctx.source),Occupant.side)
    local kingSide,moveRight = flank(ctx,side,ctx.grid.width)
    local queenSide,moveLeft = flank(ctx,side,1)
    local safe = a.negate(ctx.inCheck(side))
    local route = a.either(kingSide,queenSide)
    return {allowed=a.and_then(eligibleKing(ctx),a.and_then(safe,route)),steps={moveRight,moveLeft}}
end

return {build=build}
