-- Preserve the untrimmed canvas for sizing. An atlas entry specifies only
-- the stored pixels, placement on that canvas and optional exposure time.
local Regions={}
local function integer(n)
    return type(n)=="number" and n%1==0 and n>=0
end

local function normalize(r,width,height)
    local x,y=r.offset_x or 0,r.offset_y or 0
    assert(integer(r.x) and integer(r.y) and integer(r.w) and integer(r.h)
        and r.w>0 and r.h>0,"invalid atlas rectangle")
    assert(integer(x) and integer(y) and x+r.w<=width and y+r.h<=height,"trim outside source frame")
    assert(not r.duration or r.duration>0 and r.duration<math.huge,"invalid exposure")
    return {x=r.x,y=r.y,w=r.w,h=r.h,offset_x=x,offset_y=y,duration=r.duration}
end

function Regions.copy(f)
    assert(#f.regions==f.count,"expected one rectangle per frame")
    local out={}
    for i=1,f.count do out[i]=normalize(f.regions[i],f.width,f.height) end
    return out
end

function Regions.index(f,i)
    assert(integer(i) and i>=1 and i<=f.count,"frame outside sheet")
    if f.regions then
        local r=f.regions[i]
        return r.x,r.y,r.w,r.h
    end
    return (i-1)%f.columns*(f.width+f.spacing_x),
        math.floor((i-1)/f.columns)*(f.height+f.spacing_y),f.width,f.height
end

function Regions.duration(f,i)
    return f.regions and f.regions[i].duration or f.duration
end

function Regions.validate(f,w,h)
    for i=1,f.count do
        local x,y,rw,rh=Regions.index(f,i)
        assert(x+rw<=w and y+rh<=h,"sheet exceeds atlas bounds")
    end
end
return Regions
