-- All tile fills and highlight outlines sample identical source cells,
-- including a final partial cell when pitch does not divide the extent.
local Mask={}
function Mask.vertices(board,spot,step)
    local points={}
    for i,n in ipairs(spot.polygon) do
        local extent=i%2==1 and board.width or board.height
        local limit=math.ceil(extent/step)
        points[i]=math.abs(n-extent)<1e-7 and limit or n/step
    end
    return points
end

function Mask.outline(points,w,h)
    local path={}
    for i,n in ipairs(points) do
        local size=i%2==1 and w or h
        path[i]=math.abs(n-size)<1e-7 and size-1 or n
    end
    return path
end
return Mask
