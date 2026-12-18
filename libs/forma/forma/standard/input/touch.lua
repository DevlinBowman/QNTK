-- Interpret pointer samples in logical coordinates. The host chooses
-- the target once and supplies a monotonic time in seconds.
local Touch = {}
Touch.__index = Touch
local function distance(x,y) return math.sqrt(x*x+y*y) end
local atan = math.atan2 or math.atan

function Touch.new(spec)
    local s = spec or {}
    return setmetatable({ points={}, slop=s.threshold or 8, delay=s.hold or .5,
        speed=s.swipe or 400, interval=s.double or .3 },Touch)
end

function Touch:press(id,x,y,time)
    assert(not self.points[id],"duplicate touch")
    local p = { x=x,y=y,ox=x,oy=y,time=time }
    self.points[id] = p
    for key,other in pairs(self.points) do
        if key ~= id then p.multi,other.multi=true,true end
    end
end

local function pair(p,q,x,y)
    local ax,ay,bx,by = p.x-q.x,p.y-q.y,x-q.x,y-q.y
    local from,to = distance(ax,ay),distance(bx,by)
    local rotation = from*to > 0 and atan(ax*by-ay*bx,ax*bx+ay*by) or 0
    return { kind="transform", scale=from>0 and to/from or 1, rotation=rotation,
        x=(x+q.x)/2,y=(y+q.y)/2,dx=(x-p.x)/2,dy=(y-p.y)/2 }
end

function Touch:move(id,x,y,time)
    local p = self.points[id]
    if not p then return end
    local event
    for key,other in pairs(self.points) do
        if key ~= id then event=pair(p,other,x,y) break end
    end
    local d = distance(x-p.ox,y-p.oy)
    p.moved = p.moved or d >= self.slop
    if not event and p.moved then event={ kind="pan",dx=x-p.x,dy=y-p.y } end
    if not event and not p.multi and not p.held and time-p.time >= self.delay then
        p.held,event=true,{kind="hold",x=x,y=y}
    end
    p.x,p.y=x,y
    return event
end

function Touch:release(id,x,y,time)
    local p = self.points[id]
    if not p then return end
    local event = self:move(id,x,y,time)
    self.points[id]=nil
    if p.multi or p.held then return event end
    local dt = math.max(time-p.time,.001)
    if p.moved then
        local vx,vy=(x-p.ox)/dt,(y-p.oy)/dt
        if distance(vx,vy)>=self.speed then return {kind="swipe",vx=vx,vy=vy} end
        return event
    end
    local last = self.last
    if last and time-last.time <= self.interval and distance(x-last.x,y-last.y)<self.slop then
        self.last=nil
        return {kind="double",x=x,y=y}
    end
    self.last={time=time,x=x,y=y}
    return {kind="tap",x=x,y=y}
end

function Touch:cancel()
    self.points,self.last={},nil
end
return Touch
