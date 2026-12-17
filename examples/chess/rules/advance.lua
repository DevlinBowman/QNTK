-- Compose the displacement with the declared starting condition, path
-- check and grant. Each optional clause supplies its own instruction.
local a = require("lua.author")

local function matches(context,x,distance)
    assert(x==0 and (distance==1 or distance==2),"Advance requires {0,1} or {0,2}")
    local rank = context.nextRank
    if distance==2 then rank = a.add(rank,context.forward) end
    return a.eq(context.targetRank,rank)
end

local function displacement(use,context,derive)
    if use.offset then
        assert(not use.direction and not use.distance,"Advance.offset already specifies direction and distance")
        return matches(context,use.offset[1],use.offset[2]),use.offset[2]
    end
    assert(use.direction,"Advance requires an offset")
    local distance = use.distance or 1
    local allowed = derive("direction",function(direction)
        local unit = direction.offset
        return matches(context,unit[1]*distance,unit[2]*distance)
    end)
    return allowed,use.direction.offset[2]*distance
end

return function(use,context,derive)
    local allowed,distance = displacement(use,context,derive)
    if use.requires then allowed = a.both(derive("requires"),allowed) end
    if use.through then
        assert(distance==2,"Advance.through requires a double step")
        allowed = a.and_then(allowed,derive("through"))
    end
    local clear = a.both(a.eq(context.file,a.get(context.target,"file")),context.emptyTarget)
    local part = {allowed=a.and_then(clear,allowed)}
    if use.grants then
        assert(distance==2,"Advance.grants requires a double step")
        part.grant = derive("grants")
    end
    return part
end
