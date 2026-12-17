-- Drive one mounted scroll container. Return unused wheel motion to
-- its caller, so only an enclosing orchestrator needs to know about nesting.
local Controller = {}
Controller.__index = Controller
local function read(self)
    local p = self.root:measurement()
    return p,math.max(0,math.min(p.limit,self.root:property("offset")))
end

function Controller:to(value)
    local p,old = read(self)
    local nextValue = math.max(0,math.min(p.limit,value))
    self.root:set("offset",nextValue)
    return nextValue-old
end

function Controller:scroll(pixels)
    local _,old = read(self)
    self.velocity=0
    return pixels-self:to(old+pixels)
end

function Controller:wheel(delta)
    return -self:scroll(-delta*self.step)/self.step
end

function Controller:key(key)
    local p = read(self)
    if key=="home" then return self:to(0) end
    if key=="end" then return self:to(p.limit) end
    if key=="pageup" or key=="pagedown" then return self:scroll(key=="pageup" and -p.view or p.view) end
end

function Controller:reveal(start,size)
    local p,offset=read(self)
    if start<offset or size>p.view then return self:to(start) end
    if start+size>offset+p.view then return self:to(start+size-p.view) end
    return 0
end

function Controller:reveal_visit(visit)
    assert(self.root:contains(visit),"expected a scroll descendant")
    local p,offset=read(self)
    local frame,child=self.root:bounds("root"),visit:bounds("root")
    local scale=(p.vertical and frame.height or frame.width)/p.view
    if scale<=0 then return 0 end
    local delta=p.vertical and child.y-frame.y or child.x-frame.x
    local size=p.vertical and child.height or child.width
    return self:reveal(offset+delta/scale,size/scale)
end

function Controller:press(coord,thumb)
    local p,offset=read(self)
    self.velocity=0
    self.drag={ coord=coord,offset=offset,thumb=thumb,prev=coord }
    if thumb then self.drag.scale=p.limit/math.max(1,p.view-p.thumb) end
end

function Controller:move(coord,dt)
    local d=self.drag
    if not d then return end
    if not d.thumb and dt and dt>0 then self.velocity=(d.prev-coord)/dt end
    d.prev=coord
    return self:to(d.offset+(coord-d.coord)*(d.scale or -1))
end

function Controller:release(cancel)
    self.drag=nil
    if cancel or not self.momentum then self.velocity=0 end
end

function Controller:advance(dt)
    if self.drag or dt<=0 or self.velocity==0 then return end
    local _,offset=read(self)
    local decay=math.exp(-8*dt)
    local moved=self:to(offset+self.velocity*(1-decay)/8)
    self.velocity=self.velocity*decay
    if moved==0 or math.abs(self.velocity)<1 then self.velocity=0 end
end

function Controller:window(items,pitch,key,build)
    assert(pitch>0)
    self.root:set("extent",#items*pitch)
    local p,offset=read(self)
    self:to(offset)
    local first,last=self.range(#items,1,pitch,p.view,offset)
    self.root:set("origin",(first-1)*pitch)
    return self.populate(self.root:child(1),items,first,last,key,build)
end

return function(F)
    require("forma.standard.input.scroll")(F)
    function F.scroller(root,spec)
        local options=spec or {}
        assert((options.step or 40)>0)
        return setmetatable({root=root,step=options.step or 40,momentum=options.momentum,
            velocity=0,range=F.grid.range,populate=F.window},Controller)
    end
end
