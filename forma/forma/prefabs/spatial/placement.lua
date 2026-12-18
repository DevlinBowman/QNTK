-- Resolve author-supplied points, rectangles and mounted visits in logical
-- coordinates. Captures retain dimensions without retaining live visits.
local Placement = {}

function Placement.point(x,y)
    assert(type(x)=="number" and math.abs(x)<math.huge,"invalid x coordinate")
    assert(type(y)=="number" and math.abs(y)<math.huge,"invalid y coordinate")
    return {x=x,y=y}
end

function Placement.capture(source)
    local box = source.bounds and source:bounds("presented") or source
    local result = Placement.point(box.x,box.y)
    local width,height = box.width or box.w,box.height or box.h
    if width or height then
        assert(width and height and width>=0 and height>=0 and width<math.huge and height<math.huge,
            "expected nonnegative width and height")
        result.width,result.height = width,height
    end
    return result
end

function Placement.anchor(source,u,v)
    local box = Placement.capture(source)
    return Placement.point(box.x+u*(box.width or 0),box.y+v*(box.height or 0))
end

function Placement.center(source)
    return Placement.anchor(source,.5,.5)
end

function Placement.offset(source,dx,dy)
    local p = Placement.center(source)
    return Placement.point(p.x+dx,p.y+dy)
end

-- Change a rotated, scaled drag's pivot without moving its artwork.
function Placement.reanchor(pose,source,u,v)
    local box = Placement.capture(source)
    local dx,dy = (u-pose.u)*box.width,(v-pose.v)*box.height
    local c,s = math.cos(pose.angle)*pose.scale,math.sin(pose.angle)*pose.scale
    local p = Placement.point(pose.x+c*dx-s*dy,pose.y+s*dx+c*dy)
    p.u,p.v,p.angle,p.scale = u,v,pose.angle,pose.scale
    return p
end

return Placement
