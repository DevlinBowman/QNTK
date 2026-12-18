-- A board snapshots projected quadrilaterals in view-local space. Rows
-- are depth (x) and columns are lateral (y), matching Quali's coordinates.
local Polygon=require("forma.geometry.polygon")
local Geometry={}
Geometry.__index=Geometry

local function point(spec,u,v)
    local taper=spec.top_width or 1
    local depth=spec.top_depth or 1
    assert(taper>0 and depth>0,"positive projection ratios required")
    local t=v*(2*depth+(1-depth)*v)/(1+depth)
    local x=spec.width*(.5+(u-.5)*(taper+(1-taper)*t))
    local y=spec.height*t
    if spec.project then return spec.project(x,y) end
    return x,y
end

local function quad(spec,row,col)
    local u0,u1=(col-1)/spec.columns,col/spec.columns
    local v0,v1=(row-1)/spec.rows,row/spec.rows
    local ax,ay=point(spec,u0,v0)
    local bx,by=point(spec,u1,v0)
    local cx,cy=point(spec,u1,v1)
    local dx,dy=point(spec,u0,v1)
    return {ax,ay,bx,by,cx,cy,dx,dy}
end

local function shape(spot,left,top,reference)
    local p,ax,ay,bx,by={},math.huge,math.huge,-math.huge,-math.huge
    assert(#spot.polygon==8,"arena requires four corners")
    for i=1,8,2 do
        local x,y=spot.polygon[i]-left,spot.polygon[i+1]-top
        assert(math.abs(x)<math.huge and math.abs(y)<math.huge,"invalid arena vertex")
        p[i],p[i+1]=x,y
        ax,ay,bx,by=math.min(ax,x),math.min(ay,y),math.max(bx,x),math.max(by,y)
    end
    local w=spot.cell_width or (math.abs(p[3]-p[1])+math.abs(p[5]-p[7]))/2
    local h=spot.cell_height or (math.abs(p[8]-p[2])+math.abs(p[6]-p[4]))/2
    return {x=spot.x,y=spot.y,key=spot.x..":"..spot.y,polygon=p,
        center_x=(p[1]+p[3]+p[5]+p[7])/4,center_y=(p[2]+p[4]+p[6]+p[8])/4,
        left=ax,top=ay,w=bx-ax,h=by-ay,cell_width=w,cell_height=h,
        visual_scale=spot.visual_scale or w/reference}
end

local function append(board,input,left,top,reference)
    local spot=shape(input,left,top,reference)
    assert(not board.by_key[spot.key],"duplicate spot "..spot.key)
    board.spots[#board.spots+1]=spot
    board.by_key[spot.key]=spot
end

function Geometry.new(spec)
    local layout=spec.layout
    local source=layout or spec
    local rows,columns=source.rows,source.columns
    assert(rows>0 and columns>0 and rows%1==0 and columns%1==0,"invalid grid size")
    local w,h=spec.width or source.width,spec.height or source.height
    assert(w>0 and h>0 and w<math.huge and h<math.huge,"invalid arena dimensions")
    local board=setmetatable({rows=rows,columns=columns,width=w,height=h,spots={},by_key={}},Geometry)
    local reference=spec.reference_width or 100
    assert(reference>0,"invalid reference width")
    if layout then
        local left,top=spec.origin_x or layout.left or 0,spec.origin_y or layout.top or 0
        for _,spot in ipairs(layout.spots) do append(board,spot,left,top,reference) end
    else
        for x=1,rows do
            for y=1,columns do
                append(board,{x=x,y=y,polygon=quad(spec,x,y)},0,0,reference)
            end
        end
    end
    return board
end

function Geometry:spot(x,y) return self.by_key[x..":"..y] end

function Geometry:pick(x,y)
    for i=#self.spots,1,-1 do
        local s=self.spots[i]
        if Polygon.contains(s.polygon,x,y) then return s end
    end
end

local edges={up={1,3},right={3,5},down={7,5},left={1,7}}
function Geometry:anchor(x,y,direction)
    local s=assert(self:spot(x,y),"unknown spot")
    if not direction or direction=="center" then return s.center_x,s.center_y end
    local edge=assert(edges[direction],"unknown facing")
    local p,a,b=s.polygon,edge[1],edge[2]
    return (p[a]+p[b])/2,(p[a+1]+p[b+1])/2
end

function Geometry:ground(x,y,u,v)
    local p=assert(self:spot(x,y),"unknown spot").polygon
    local function interpolate(i)
        local top=p[i]*(1-u)+p[i+2]*u
        local bottom=p[i+6]*(1-u)+p[i+4]*u
        return top*(1-v)+bottom*v
    end
    return interpolate(1),interpolate(2)
end
return Geometry
