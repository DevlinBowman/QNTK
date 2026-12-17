-- Keep an exclusive press bound to its original visit across movement.
-- Recognition is independent of the application's permission to accept a drop.
local Gesture = {}
Gesture.__index = Gesture

function Gesture.new(pointer, options)
    options = options or {}
    local threshold = options.threshold or 8
    assert(threshold > 0 and threshold < math.huge, "invalid drag threshold")
    return setmetatable({ pointer = pointer, stream = options.stream or "pointer",
        threshold = threshold, hold = options.hold or math.huge }, Gesture)
end

function Gesture:cancel()
    if not self.claim then return false end
    local active = self.claim:cancel()
    self.claim, self.source = nil, nil
    return active
end

function Gesture:press(x,y)
    self:cancel()
    local key, owner, b = self.pointer:pick(x,y)
    if not owner then return end
    self.claim = self.pointer.ui:capture(self.stream, owner)
    self.source, self.x, self.y, self.elapsed, self.dragging = b, x, y, 0, false
    self.u, self.v = (x - b.x) / b.width, (y - b.y) / b.height
    return key, owner
end

function Gesture:move(x,y,dt)
    if not self.claim then return end
    if self.claim:status() ~= "held" or not self.pointer:eligible(self.source) then
        self:cancel()
        return "cancelled"
    end
    local dx, dy = x - self.x, y - self.y
    self.elapsed = self.elapsed + (dt or 0)
    self.dragging = self.dragging or dx * dx + dy * dy >= self.threshold * self.threshold
    return self.dragging and "drag" or self.elapsed >= self.hold and "hold" or "press", self.source
end

function Gesture:release(x,y)
    local phase, source = self:move(x,y)
    if not source then return phase end
    self.claim:release()
    self.claim, self.source = nil, nil
    local key, owner, target = self.pointer:pick(x,y)
    if phase == "drag" then return "drop", source, target end
    if owner ~= source.owner or key ~= source.key or target.occurrence ~= source.occurrence then
        return "cancelled", source
    end
    return phase == "hold" and "hold" or "click", source, target
end

return Gesture
