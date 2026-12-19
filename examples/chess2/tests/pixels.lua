-- Observe final physical coordinates under a fractional viewport and a
-- high-DPI target. The board must keep its hit grid while sprites snap.
local function whole(n)
    assert(math.abs(n-math.floor(n+.5))<1e-6,"fractional pixel: "..n)
end

return function(screen,g)
    local dimensions,dpi,draw,printText = g.getDimensions,g.dpi,g.draw,g.print
    g.getDimensions = function() return 873,679 end
    g.dpi = 2
    local sprites,labels = 0,0
    local function check(x,y,sx,sy)
        local left,top = g.transformPoint(x,y)
        local right,bottom = g.transformPoint(x+sx,y+sy)
        whole(left*g.dpi)
        whole(top*g.dpi)
        local pitch = (right-left)*g.dpi
        whole(pitch)
        assert(pitch>=1-1e-6 and math.abs(pitch-(bottom-top)*g.dpi)<1e-6)
        return pitch
    end
    function g.draw(image,quad,x,y,r,sx,sy)
        if g.getShader() then
            -- The status shader reserves one physical sprite pixel on each side.
            check(x,y,sx*quad.w/(quad.w+2),sy*quad.h/(quad.h+2))
            sprites = sprites+1
        end
        draw(image,quad,x,y,r,sx,sy)
    end
    function g.print(value,x,y,r,sx,sy)
        assert(math.abs(check(x,y,sx,sy)-1)<1e-6)
        printText(value,x,y,r,sx,sy)
        assert(g.printed[g.count].font.pixel)
        labels = labels+1
    end
    screen:draw()
    assert(sprites==32 and labels>16)
    g.getDimensions,g.dpi,g.draw,g.print = dimensions,dpi,draw,printText
end
