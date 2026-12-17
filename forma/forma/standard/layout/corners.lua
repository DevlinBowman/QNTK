-- Tessellate an independently rounded panel in clockwise order. Adjacent
-- arcs cannot cross even when a panel shrinks below the requested radius.
return function(g,c)
    local points={}
    local w,h=c.width,c.height
    if w<=0 or h<=0 then return end
    local function corner(x,y,angle,r)
        r=math.min(w/2,h/2,r<0 and c.radius or r)
        local cx=x==0 and r or x-r
        local cy=y==0 and r or y-r
        local steps=math.max(1,math.ceil(math.sqrt(r)*2))
        for i=0,steps do
            local theta=angle+i/steps*math.pi/2
            points[#points+1]=cx+math.cos(theta)*r
            points[#points+1]=cy+math.sin(theta)*r
            if r==0 then break end
        end
    end
    corner(0,0,math.pi,c.top_left)
    corner(w,0,1.5*math.pi,c.top_right)
    corner(w,h,0,c.bottom_right)
    corner(0,h,math.pi/2,c.bottom_left)
    g.polygon("fill",points)
end
