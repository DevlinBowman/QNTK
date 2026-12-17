-- Resolve pixel alignment in the active target, including DPI, parent
-- translation and axis-aligned scaling. Logical layout stays untouched.
local Grid={}
local function round(value) return math.floor(value+.5) end

function Grid.dpi(g)
    g=g or love and love.graphics
    if not g then return 1 end
    local canvas=g.getCanvas and g.getCanvas()
    local target=canvas and canvas.getDPIScale and canvas or g
    return math.max(1,target.getDPIScale and target:getDPIScale() or 1)
end

function Grid.snap(value,g)
    local dpi=Grid.dpi(g)
    return round(value*dpi)/dpi
end

function Grid.axes(g)
    g=g or love and love.graphics
    local dpi=Grid.dpi(g)
    if not (g and g.transformPoint) then return 0,0,dpi,dpi end
    local x,y=g.transformPoint(0,0)
    local xx,xy=g.transformPoint(1,0)
    local yx,yy=g.transformPoint(0,1)
    if math.abs(xy-y)>1e-7 or math.abs(yx-x)>1e-7 or xx==x or yy==y then return end
    return x*dpi,y*dpi,(xx-x)*dpi,(yy-y)*dpi
end

function Grid.origin(x,y,g)
    local ox,oy,dx,dy=Grid.axes(g)
    if not ox then return x,y end
    return (round(ox+dx*x)-ox)/dx,(round(oy+dy*y)-oy)/dy
end

function Grid.scale(value,pitch,cover)
    if value<=0 then return value end
    local physical=value*math.abs(pitch)
    local count=cover and math.ceil(physical-1e-7) or math.floor(physical+1e-7)
    if count<1 then return value end
    return count/math.abs(pitch)
end

function Grid.multiple(scale,g,cover)
    local _,_,dx,dy=Grid.axes(g)
    if not dx or math.abs(math.abs(dx)-math.abs(dy))>1e-7 then return scale end
    return Grid.scale(scale,dx,cover)
end

function Grid.fit(rect,w,h,g,cap)
    assert(w>0 and h>0,"invalid pixel source dimensions")
    local scale=Grid.multiple(math.min(rect.w/w,rect.h/h,cap or math.huge),g)
    local x,y=Grid.origin(rect.x+(rect.w-w*scale)/2,rect.y+(rect.h-h*scale)/2,g)
    return x,y,scale
end
return Grid
