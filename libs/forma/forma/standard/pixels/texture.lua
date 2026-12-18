-- Map an indexed pixel stamp through a convex cell's four corners using
-- inverse bilinear coordinates. Sample pixel centers with nearest filtering.
local function inverse(p,x,y)
    local ax,ay=p[3]-p[1],p[4]-p[2]
    local bx,by=p[7]-p[1],p[8]-p[2]
    local cx,cy=p[5]-p[7]-ax,p[6]-p[8]-ay
    local u,v=.5,.5
    for _=1,8 do
        local dx=x-p[1]-ax*u-bx*v-cx*u*v
        local dy=y-p[2]-ay*u-by*v-cy*u*v
        if dx*dx+dy*dy<1e-14 then return u,v end
        local a,b,c,d=ax+cx*v,bx+cx*u,ay+cy*v,by+cy*u
        local det=a*d-b*c
        if math.abs(det)<1e-10 then return end
        u,v=u+(d*dx-b*dy)/det,v+(a*dy-c*dx)/det
    end
end

return function(self,p,rows,empty)
    assert(#p==8 and #rows>0 and #rows[1]>0,"invalid texture")
    local w,h=#rows[1],#rows
    for _,line in ipairs(rows) do assert(#line==w,"inconsistent texture width") end
    local left,right,top,bottom=self.width,0,self.height,0
    for i=1,8,2 do
        left,right=math.min(left,math.floor(p[i])),math.max(right,math.ceil(p[i]))
        top,bottom=math.min(top,math.floor(p[i+1])),math.max(bottom,math.ceil(p[i+1]))
    end
    for y=math.max(0,top),math.min(self.height,bottom)-1 do
        for x=math.max(0,left),math.min(self.width,right)-1 do
            local u,v=inverse(p,x+.5,y+.5)
            if u and u>=0 and u<1 and v>=0 and v<1 then
                local i=math.floor(u*w)+1
                local ink=rows[math.floor(v*h)+1]:sub(i,i)
                if ink~=(empty or ".") then self:dot(x,y,ink) end
            end
        end
    end
end
