-- Keep an exclusive press bound to its original visit across movement.
-- Recognition is independent of the application's permission to accept a drop.
local same = require("forma.standard.input.pointer.hover").same
local Drag = require("forma.standard.input.pointer.drag")
local Gesture = {}
Gesture.__index = Gesture

function Gesture.new(pointer, options)
    options = options or {}
    local threshold = options.threshold or 8
    assert(threshold > 0 and threshold < math.huge, "invalid drag threshold")
    local function pick(x,y) return pointer:pick(x,y) end
    return setmetatable({ pointer = pointer, stream = options.stream or "pointer",
        resolve = options.resolve or pick,
        threshold = threshold, hold = options.hold or math.huge, grab = options.grab }, Gesture)
end

local function finish(self)
    local drag = self.drag
    self.source,self.claim,self.drag,self.config = nil,nil,nil,nil
    if drag and drag.present then drag.present(nil) end
end

function Gesture:cancel()
    if not self.source then return false end
    local active = self.claim==nil or self.claim:cancel()
    finish(self)
    return active
end

function Gesture:press(x,y)
    self:cancel()
    local key, owner, b = self.resolve(x,y)
    if not owner then return end
    self.config = Drag.config(owner)
    if not self.config or self.config.capture~="on_claim" then
        self.claim = self.pointer.ui:capture(self.stream, owner)
    end
    self.source, self.x, self.y, self.elapsed, self.dragging = b, x, y, 0, false
    self.u, self.v = (x - b.x) / b.width, (y - b.y) / b.height
    self.recognized = false
    return key, owner
end

local function recognize(self,x,y)
    local config = self.config
    local threshold = config and config.threshold or self.threshold
    local hold = config and config.hold or self.hold
    local dx,dy = x-self.x,y-self.y
    self.dragging = self.dragging or dx*dx+dy*dy>=threshold*threshold
    if not self.dragging and self.elapsed<hold then return "press" end
    if not self.recognized then
        self.recognized = true
        local accepted = not self.grab or self.grab(self.source,x,y)
        if accepted and config then
            self.claim = self.claim or self.pointer.ui:capture(self.stream,self.source.owner)
            self.drag = Drag.start(config,self)
        end
    end
    return self.dragging and "drag" or "hold"
end

function Gesture:move(x,y,dt)
    if not self.source then return end
    if (self.claim and self.claim:status()~="held") or not self.pointer:eligible(self.source) then
        self:cancel()
        return "cancelled"
    end
    dt = dt or 0
    self.elapsed = self.elapsed+dt
    local phase = recognize(self,x,y)
    if self.drag then Drag.update(self.drag,x,y,dt) end
    return phase,self.source
end

function Gesture:pose()
    return self.drag and self.drag.pose
end

function Gesture:release(x,y)
    local phase, source = self:move(x,y)
    if not source then return phase end
    local pose = self:pose()
    if self.claim then self.claim:release() end
    finish(self)
    local _, _, destination = self.resolve(x,y)
    if phase == "drag" then return "drop", source, destination, pose end
    if not same(source,destination) then
        return "cancelled", source
    end
    return phase == "hold" and "hold" or "click", source, destination
end

return Gesture
