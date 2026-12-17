-- Rasterize in source pixels. Each coordinate has one final ink, so
-- overlapping strokes and shared corners cannot accumulate opacity.
local Raster={}
Raster.__index=Raster

function Raster.new(w,h)
    assert(w>0 and h>0 and w%1==0 and h%1==0,"invalid pixel canvas")
    return setmetatable({width=w,height=h,rows={}},Raster)
end

function Raster:dot(x,y,ink)
    assert(x%1==0 and y%1==0,"expected integer pixel coordinates")
    if x<0 or y<0 or x>=self.width or y>=self.height then return end
    local row=self.rows[y] or {}
    self.rows[y]=row
    row[x]=ink
end

function Raster:line(x,y,u,v,ink)
    assert(x%1==0 and y%1==0 and u%1==0 and v%1==0,"invalid line endpoints")
    if x>u or x==u and y>v then x,y,u,v=u,v,x,y end
    local dx,dy=u-x,-math.abs(v-y)
    local step,err=y<v and 1 or -1,dx+dy
    while true do
        self:dot(x,y,ink)
        if x==u and y==v then return end
        local twice=err*2
        if twice>=dy then err,x=err+dy,x+1 end
        if twice<=dx then err,y=err+dx,y+step end
    end
end

function Raster:rect(x,y,w,h,ink,outline)
    assert(w%1==0 and h%1==0 and w>=0 and h>=0,"invalid rectangle")
    if w==0 or h==0 then return end
    local right,bottom=x+w-1,y+h-1
    if outline then
        self:line(x,y,right,y,ink)
        self:line(x,bottom,right,bottom,ink)
        self:line(x,y,x,bottom,ink)
        self:line(right,y,right,bottom,ink)
    else
        for j=math.max(y,0),math.min(bottom,self.height-1) do
            for i=math.max(x,0),math.min(right,self.width-1) do self:dot(i,j,ink) end
        end
    end
end

local function crossings(points,y)
    local edges,prev={},#points-1
    for i=1,#points,2 do
        local x1,y1,x2,y2=points[prev],points[prev+1],points[i],points[i+1]
        if (y1>y)~=(y2>y) then edges[#edges+1]=x1+(x2-x1)*(y-y1)/(y2-y1) end
        prev=i
    end
    table.sort(edges)
    return edges
end

function Raster:polygon(points,ink,outline)
    assert(#points>=6 and #points%2==0,"invalid polygon")
    if outline then
        local prev=#points-1
        for i=1,#points,2 do
            self:line(math.floor(points[prev]),math.floor(points[prev+1]),
                math.floor(points[i]),math.floor(points[i+1]),ink)
            prev=i
        end
        return
    end
    local top,bottom=self.height,0
    for i=2,#points,2 do top,bottom=math.min(top,points[i]),math.max(bottom,points[i]) end
    for y=math.max(0,math.ceil(top-.5)),math.min(self.height-1,math.ceil(bottom-.5)-1) do
        local xs=crossings(points,y+.5)
        for i=1,#xs,2 do
            local a,b=math.ceil(xs[i]-.5),math.ceil(xs[i+1]-.5)
            self:rect(a,y,b-a,1,ink)
        end
    end
end

function Raster:stamp(rows,x,y,empty)
    for i,line in ipairs(rows) do
        for j=1,#line do
            local ink=line:sub(j,j)
            if ink~=(empty or ".") then self:dot(x+j-1,y+i-1,ink) end
        end
    end
end

function Raster:runs()
    local out={}
    for y=0,self.height-1 do
        local row=self.rows[y]
        if row then
            local run
            for x=0,self.width-1 do
                local ink=row[x]
                if not ink then run=nil
                elseif run and run.ink==ink then run.w=run.w+1
                else
                    run={x=x,y=y,w=1,ink=ink}
                    out[#out+1]=run
                end
            end
        end
    end
    return out
end
Raster.texture=require("forma.standard.pixels.texture")
return Raster
