-- Offer opt-in relationships between public placements. Callers choose
-- the candidates and their order, including the winner of a distance tie.
local P = require("forma.prefabs.spatial.placement")
local Space = {
    point=P.point, capture=P.capture, anchor=P.anchor, center=P.center,
    offset=P.offset, reanchor=P.reanchor,
}

-- Extend the reference row's pitch in either direction. A point exactly
-- on a line belongs to the row starting there, so it advances a full row.
function Space.nextRow(from,row)
    local p,box = P.center(from),P.capture(row)
    assert(box.height and box.height>0,"expected a positive row height")
    local index = math.floor((p.y-box.y)/box.height)+1
    return P.point(p.x,box.y+index*box.height)
end

function Space.distance(from,to)
    local a,b = P.center(from),P.center(to)
    return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
end

function Space.nearest(from,candidates)
    local origin = P.center(from)
    local best,index,distance
    for i,candidate in ipairs(candidates) do
        local center = P.center(candidate)
        local d = (center.x-origin.x)^2+(center.y-origin.y)^2
        if not distance or d<distance then
            best,index,distance = candidate,i,d
        end
    end
    return best,index
end

-- A circular contact model, with a designated crown for interior hits.
-- A point with no radius is already a fully specified contact.
function Space.contact(from,against,options)
    options = options or {}
    local a,box = P.center(from),P.capture(against)
    local b = P.center(box)
    local radius = options.radius or (box.width or 0)/2
    assert(radius>=0 and radius<math.huge,"invalid contact radius")
    local dx,dy = a.x-b.x,a.y-b.y
    local distance = math.sqrt(dx*dx+dy*dy)
    if distance==0 or distance<(options.interior or 0) then
        return P.offset(b,0,-radius)
    end
    return P.offset(b,radius*dx/distance,radius*dy/distance)
end

return Space
