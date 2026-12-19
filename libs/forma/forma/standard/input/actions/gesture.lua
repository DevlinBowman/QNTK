-- Turn pointer samples or navigation focus into one captured interaction.
-- Modal eligibility and the original Forma visit must survive until release.
local same = require("forma.standard.input.pointer.hover").same
local Capture = require("forma.standard.input.pointer.gesture")
local Gesture = {}
Gesture.__index = Gesture

function Gesture.new(focus,profile)
    if focus.input.grab then
        assert(focus.input.canDrop and focus.input.clear,"grab requires canDrop and clear")
    end
    local self = setmetatable({focus=focus,input=focus.input},Gesture)
    self.capture = Capture.new(focus.pointer,{
        threshold=profile.drag,hold=profile.hold,
        resolve=function(x,y)
            if self.active.pointer then return focus.pointer:pick(x,y) end
            local id,item = self:target(x,y)
            return id,item and item.owner,item
        end,
        grab=function(source,x,y) return self:grab(source,x,y) end,
    })
    return self
end

-- Coordinates measure travel for every device. Only a pointer picks by location.
function Gesture:target(x,y)
    if self.active.pointer then return self.focus:pick(x,y) end
    local item = self.focus.nav:resolve()
    return item and item.key,item
end

function Gesture:grab(source,x,y)
    local held = self.active
    held.grabbed = self.input.grab and self.input:grab(source.key,held.action) or false
    if held.grabbed then self.focus:point(self:target(x,y)) end
    return held.grabbed and held.pointer
end

function Gesture:cancel()
    self.capture:cancel()
    self.active = nil
end

function Gesture:start(action,owner,key,item,x,y,pointer)
    if self.active or not item then return end
    self.active = {action=action,owner=owner,key=key,source=item,x=x,y=y,pointer=pointer}
    self.capture:press(x,y)
    if not same(self.capture.source,item) then self:cancel() end
end

function Gesture:move(x,y,dt)
    local held = self.active
    if not held then return end
    held.x,held.y = x,y
    local phase = self.capture:move(x,y,dt)
    if phase=="cancelled" then
        self:cancel()
        if held.grabbed then self.input:clear() end
    end
end

-- Report only completed pointer misses. Losing capture, an obsolete
-- target and a return to the source keep their existing cancellation rules.
local function reject(input,held,pose)
    input:clear()
    if held.pointer and input.rejectedDrop then input:rejectedDrop(held.source,pose) end
end

function Gesture:finish(owner,key,x,y)
    local held = self.active
    if not held or held.owner~=owner or held.key~=key then return end
    if not held.pointer then x,y = held.x,held.y end
    local phase,_,released,pose = self.capture:release(x,y)
    local id,target = self:target(x,y)
    self.active = nil
    if phase=="drop" and held.grabbed and not target and not released then
        return reject(self.input,held,pose)
    end
    if phase=="cancelled" or not same(target,released) then
        if held.grabbed then self.input:clear() end
        return
    end
    if held.grabbed then
        if same(held.source,target) then return end
        if not self.input:canDrop(id,held.action) then return reject(self.input,held,pose) end
    elseif not same(held.source,target) then
        return
    end
    if self.input.activate then self.input:activate(id,held.action) end
end

function Gesture:verify()
    if not self.active then return end
    for _,item in ipairs(self.focus.nav:sequence()) do
        if same(self.active.source,item) then return end
    end
    self:cancel()
    if self.input.clear then self.input:clear() end
end

return Gesture
