-- Restore the frozen chess-v3 rulebook solely for verified migration.
-- An advance lands on an empty cell. Offsets set the displacement.
-- Only an explicit path condition inspects intervening lattice points.
local a = require("lua.author")

local function displacement(use,ctx,derive)
    if use.offset then
        assert(not use.direction and not use.distance,"offset already supplies direction and distance")
        return ctx.grid:offset(use.offset,ctx.orient),use.offset[1],use.offset[2]
    end
    assert(use.direction,"supply offset or direction")
    local distance = use.distance or 1
    local unit = use.direction.offset
    local allowed = derive("direction",function(direction)
        local delta = direction.offset
        local n = use.distance and derive("distance") or 1
        return a.both(a.eq(ctx.grid.dx,a.mul(ctx.orient(delta[1]),n)),
            a.eq(ctx.grid.dy,a.mul(ctx.orient(delta[2]),n)))
    end)
    return allowed,unit[1]*distance,unit[2]*distance
end

local function through(ctx,dx,dy,condition)
    local n,r = math.abs(dx),math.abs(dy)
    while r~=0 do n,r = r,n%r end
    assert(n>1,"through requires an intermediate square")
    local clear
    for i=1,n-1 do
        local square = {
            file=a.add(ctx.file,ctx.orient(dx*i/n)),
            rank=a.add(ctx.rank,ctx.orient(dy*i/n)),
        }
        local test = condition:build(square)
        clear = clear and a.and_then(clear,test) or test
    end
    return clear
end

return function(use,ctx,derive)
    local allowed,dx,dy = displacement(use,ctx,derive)
    if use.requires then allowed = a.both(derive("requires"),allowed) end
    if use.through then
        local clear = derive("through",function(condition) return through(ctx,dx,dy,condition) end)
        allowed = a.and_then(allowed,clear)
    end
    local part = {allowed=a.and_then(ctx.emptyTarget,allowed)}
    if use.grants then
        assert(dx==0 and dy==2,"en passant requires a forward double step")
        part.grant = derive("grants")
    end
    return part
end
