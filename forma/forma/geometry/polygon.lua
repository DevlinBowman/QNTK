-- Apply one half-open crossing rule to local and projected hit shapes.
-- Published region snapshots own their cropped vertices.
local Polygon={}
function Polygon.contains(points,x,y)
    local inside,prev=false,#points-1
    for i=1,#points,2 do
        local ax,ay,bx,by=points[prev],points[prev+1],points[i],points[i+1]
        if (ay>y)~=(by>y) and x<(bx-ax)*(y-ay)/(by-ay)+ax then inside=not inside end
        prev=i
    end
    return inside
end

function Polygon.update(item,points)
    local old=item.polygon
    if not points then
        item.polygon=nil
        return old~=nil
    end
    assert(#points>=6 and #points%2==0,"invalid region polygon")
    local changed=not old or #points~=#old
    for i,value in ipairs(points) do
        assert(type(value)=="number" and math.abs(value)<math.huge,"invalid polygon vertex")
        changed=changed or value~=old[i]
    end
    if changed then
        item.polygon={}
        for i,v in ipairs(points) do item.polygon[i]=v end
    end
    return changed
end

local function cut(points,axis,edge,sign)
    local out,prev={},#points-1
    for i=1,#points,2 do
        local a,b=points[prev+axis],points[i+axis]
        local keep=(b-edge)*sign>=0
        if keep~=((a-edge)*sign>=0) then
            local t=(edge-a)/(b-a)
            for d=0,1 do out[#out+1]=points[prev+d]+t*(points[i+d]-points[prev+d]) end
        end
        if keep then out[#out+1],out[#out+2]=points[i],points[i+1] end
        prev=i
    end
    return out
end

function Polygon.project(points,left,top,sx,sy,x,y,right,bottom)
    local p={}
    for i=1,#points,2 do p[i],p[i+1]=left+points[i]*sx,top+points[i+1]*sy end
    p=cut(cut(p,0,x,1),0,right,-1)
    p=cut(cut(p,1,y,1),1,bottom,-1)
    local minX,minY,maxX,maxY=right,bottom,x,y
    for i=1,#p,2 do
        minX,minY=math.min(minX,p[i]),math.min(minY,p[i+1])
        maxX,maxY=math.max(maxX,p[i]),math.max(maxY,p[i+1])
    end
    return p,minX,minY,maxX,maxY
end
return Polygon
