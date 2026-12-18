-- Paint sprite replacements and echoes from sparse local pixels.
-- Positions and history come from the application, never the draw clock.
local P = require("forma.prefabs.visual.paint")
local space = require("forma.prefabs.spatial")
local S = {}

local function sprite(c,pixel,x,y,ink,stride)
    for i,p in ipairs(c.pixels) do
        if not stride or (i-1)%stride==0 then pixel(x+p.x,y+p.y,ink or p.ink) end
    end
end

S.flash = P.define("flash",{duration=.15,hold=.6},function(s,t,c,pixel)
    local ink
    if t<s.hold then ink = assert(c.ink or s.ink,"supply a flash ink") end
    sprite(c,pixel,0,0,ink)
end)
S.blink = P.define("blink",{duration=.5,count=3,duty=.5},function(s,t,c,pixel)
    if t==1 or (t*s.count)%1<s.duty then sprite(c,pixel,0,0) end
end)
S.silhouette = P.define("silhouette",{duration=.25},function(s,t,c,pixel)
    local ink = assert(c.ink or s.ink,"supply a silhouette ink")
    sprite(c,pixel,0,0,ink)
end)
S.ghost = P.define("ghost",{duration=.45,dx=6,dy=-4,stride=2},function(s,t,c,pixel)
    assert(s.stride>0 and s.stride%1==0,"expected positive integer stride")
    if t<1 then sprite(c,pixel,s.dx,s.dy,c.ink or s.ink,s.stride) end
end)
S.smear = P.define("smear",{duration=.16,dx=-12,dy=0},function(s,t,c,pixel)
    local weight = math.sin(t*math.pi)
    local dx,dy = (c.dx or s.dx)*weight,(c.dy or s.dy)*weight
    for _,p in ipairs(c.pixels) do
        P.line(pixel,s.grid,p.x,p.y,p.x+dx,p.y+dy,p.ink)
    end
end)
S.shadowSeparation = P.define("shadowSeparation",{
    duration=.3,width=12,depth=3,shrink=.5,height=24,
},function(s,t,c,pixel)
    assert(s.height>0 and s.height<math.huge and s.depth>=0 and s.depth<math.huge,"invalid shadow dimensions")
    local height = c.height or t*s.height
    local scale = 1-s.shrink*math.min(1,math.max(0,height/s.height))
    local rows = math.floor(s.depth*scale/s.grid)
    for i=-rows,rows do
        local width = s.width*scale*math.sqrt(1-(i/math.max(1,rows))^2)
        P.line(pixel,s.grid,-width,height+i*s.grid,width,height+i*s.grid)
    end
end)

local function history(s,t,c,pixel,echo)
    local origin = space.center(c.at or c)
    local x,y = 0,0
    local count = math.ceil(math.min(#c.history,s.count)*(1-t))
    for n=1,count do
        -- Paint distant echoes first. A trail starts at the current point.
        local i = echo and count-n+1 or n
        local p = space.center(c.history[#c.history-i+1])
        local u,v = p.x-origin.x,p.y-origin.y
        if echo then
            sprite(c,pixel,u,v,c.ink or s.ink,1+(i-1)*s.fade)
        else
            P.line(pixel,s.grid,x,y,u,v)
        end
        x,y = u,v
    end
end
S.trail = P.define("trail",{duration=.3,count=12},history)
S.afterimage = P.define("afterimage",{duration=.28,count=4,fade=1},function(s,t,c,pixel)
    assert(s.fade>=0 and s.fade%1==0,"expected nonnegative integer fade")
    history(s,t,c,pixel,true)
end)
return S
