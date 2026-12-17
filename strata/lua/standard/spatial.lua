-- Define square-grid relationships as pure expressions over game-designated coordinate fields.
local a = require("lua.author")
local grid = {}

local function delta(left,right,field)
    return a.abs(a.sub(a.get(left,field),a.get(right,field)))
end

function grid.metric(dx,dy,adjacency)
    if adjacency=="orthogonal" then return a.add(dx,dy) end
    assert(adjacency=="diagonal","unknown grid adjacency")
    return a.max(dx,dy)
end

function grid.distance(left,right)
    return grid.metric(delta(left,right,"x"),delta(left,right,"y"),"diagonal")
end

function grid.orthogonal(left,right)
    return grid.metric(delta(left,right,"x"),delta(left,right,"y"),"orthogonal")
end

function grid.within(items, origin, radius, key)
    return a.filter(items,key,a.negate(a.lt(radius,grid.distance(origin,a.var(key)))))
end

function grid.offset(origin, subject, dx, dy)
    local function axis(field, displacement)
        return a.eq(a.add(a.get(origin,field),displacement),a.get(subject,field))
    end
    return a.both(axis("x",dx),axis("y",dy))
end

return grid
