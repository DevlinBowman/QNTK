-- Draw a burst directly from normalized time. All coordinates resolve
-- on the chosen output grid and every ink comes from the caller.
local P = require("forma.prefabs.visual.paint")
local A = {}
local tau = math.pi*2

local function fan(s,t,c,pixel)
    if t>=1 then return end
    for i=1,s.count do
        local f = (i-.5+s.jitter*(P.noise(s.seed,i)-.5))/s.count
        local angle = s.angle+(f-.5)*s.spread
        local d = s.radius+s.distance*t*(1-s.jitter*P.noise(s.seed+1,i))
        local h = d+s.length*(1-t)
        local x,y,dy = math.cos(angle),math.sin(angle),s.gravity*t*t
        P.line(pixel,s.grid,d*x,d*y+dy,h*x,h*y+dy)
    end
end

A.impactLines = P.define("impactLines",{
    duration=.18,count=10,radius=10,distance=12,length=14,angle=0,spread=tau,
    gravity=0,seed=1,jitter=0,
},fan)
A.spark = P.define("spark",{
    duration=.34,count=12,radius=0,distance=46,length=7,angle=-math.pi/2,spread=4,
    gravity=24,seed=7,jitter=.65,
},fan)
A.dustPuff = P.define("dustPuff",{
    duration=.4,count=9,radius=3,distance=20,rise=9,seed=3,
},function(s,t,c,pixel)
    if t>=1 then return end
    for i=1,s.count do
        local x = (i%2==0 and 1 or -1)*s.distance*(.2+.8*P.noise(s.seed,i))*math.sqrt(t)
        local y = -s.rise*t*P.noise(s.seed+1,i)
        local r = s.radius*math.sin(math.pi*math.sqrt(t))
        local steps = math.floor(r/s.grid)
        for a=-steps,steps do
            for b=-steps,steps do
                if a*a+b*b<=steps*steps then pixel(x+a*s.grid,y+b*s.grid) end
            end
        end
    end
end)

A.shockwave = P.define("shockwave",{
    duration=.36,radius=40,inner=0,thickness=2,aspect=1,
},function(s,t,c,pixel)
    if t>=1 then return end
    local outer = s.inner+(s.radius-s.inner)*t
    local inner = math.max(0,outer-s.thickness)
    local steps = math.max(1,math.ceil(outer*tau/s.grid))
    for i=1,steps do
        local a = i*tau/steps
        local x,y = math.cos(a),math.sin(a)*s.aspect
        P.line(pixel,s.grid,x*inner,y*inner,x*outer,y*outer)
    end
end)
A.pixelScatter = P.define("pixelScatter",{
    duration=.65,distance=54,gravity=42,seed=11,spread=tau,angle=-math.pi/2,
},function(s,t,c,pixel)
    if t>=1 then return end
    for i,p in ipairs(c.pixels) do
        local a = s.angle+s.spread*(P.noise(s.seed,i)-.5)
        local d = s.distance*t*(.25+.75*P.noise(s.seed+1,i))
        pixel(p.x+d*math.cos(a),p.y+d*math.sin(a)+s.gravity*t*t,p.ink)
    end
end)
return A
