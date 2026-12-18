-- Map source pixels into an anchored rectangle and clip oversize content
-- in host coordinates without changing shared texture settings.
local Grid=require("forma.geometry.pixels")
local Fit={}
function Fit.rect(mode,w,h,width,height,ax,ay,pixel,g)
    local sx,sy=width/w,height/h
    if mode~="stretch" then
        local scale=math.min(sx,sy)
        if mode=="cover" then scale=math.max(sx,sy)
        elseif mode=="native" or mode=="tile" then scale=1
        elseif mode=="scale_down" then scale=math.min(1,scale)
        else assert(mode=="contain","unknown fit mode") end
        if pixel and mode~="tile" then scale=Grid.multiple(scale,g,mode=="cover") end
        sx,sy=scale,scale
    end
    local x,y=(width-w*sx)*ax,(height-h*sy)*ay
    if pixel then x,y=Grid.origin(x,y,g) end
    return x,y,sx,sy
end

function Fit.tint(c)
    local t=c.tint
    if t then love.graphics.setColor(t[1],t[2],t[3],t[4]*c.opacity)
    else love.graphics.setColor(1,1,1,c.opacity) end
end

function Fit.draw(c,item,quad)
    local g=love.graphics
    local w,h=item:dimensions()
    local x,y,sx,sy=Fit.rect(c.fit,w,h,c.width,c.height,c.anchor_x,c.anchor_y,c.pixel,g)
    if c.pivot_x then x=c.width*c.anchor_x-(c.flip_x and w-c.pivot_x or c.pivot_x)*sx end
    if c.pivot_y then y=c.height*c.anchor_y-(c.flip_y and h-c.pivot_y or c.pivot_y)*sy end
    if c.pixel and (c.pivot_x or c.pivot_y) then x,y=Grid.origin(x,y,g) end
    Fit.tint(c)
    local tx,ty=0,0
    if quad then tx,ty=item:trim_offset(c.frame) end
    local function draw(u,v)
        u=u+(c.flip_x and w-tx or tx)*sx
        v=v+(c.flip_y and h-ty or ty)*sy
        local sx,sy=c.flip_x and -sx or sx,c.flip_y and -sy or sy
        if quad then g.draw(item:get(),quad,u,v,0,sx,sy)
        else g.draw(item:get(),u,v,0,sx,sy) end
    end
    if c.fit=="tile" or x<0 or y<0 or x+w*sx>c.width or y+h*sy>c.height then
        local left,top=g.transformPoint(0,0)
        local right,bottom=g.transformPoint(c.width,c.height)
        g.intersectScissor(left,top,right-left,bottom-top)
    end
    if c.fit~="tile" then return draw(x,y) end
    for v=0,c.height-1e-8,h do
        for u=0,c.width-1e-8,w do draw(u,v) end
    end
end
return Fit
