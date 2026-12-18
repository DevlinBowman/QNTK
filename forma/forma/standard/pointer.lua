-- Keep a single hover owner over the last presented rectangles. A hover
-- repaint must not swallow a press in the same batch of LÖVE events.
local Polygon = require("forma.geometry.polygon")
local Pointer = {}
Pointer.__index = Pointer

function Pointer.same(a,b)
    return a and b and a.owner==b.owner and a.key==b.key and a.occurrence==b.occurrence
end

function Pointer.new(ui, channel)
    return setmetatable({ ui = ui, channel = channel or "action", items = {} }, Pointer)
end

function Pointer:hover(owner)
    if self.hot == owner then return false end
    if self.hot and self.hot:alive() then self.hot:set("hovered", false) end
    self.hot = owner
    if owner then owner:set("hovered", true) end
    return true
end

function Pointer:refresh()
    local stamp, revision = self.ui:region_revision()
    if self.stamp == stamp and self.revision == revision then return false end
    local items = self.ui:regions(self.channel)
    if not items then return false end
    self.items, self.stamp, self.revision = items, stamp, revision
    if self.hot then
        local _, owner = self:pick(self.x, self.y)
        if owner ~= self.hot then self:hover(nil) end
    end
    return true
end

function Pointer:eligible(b)
    if self.channel == "action" then return b.owner:accepts_action(b.key) end
    return b.owner:alive()
end

function Pointer:pick(x, y)
    self.x, self.y = x, y
    if not x then return end
    for _, b in ipairs(self.items) do
        if x >= b.x and x < b.x + b.width and y >= b.y and y < b.y + b.height
            and (not b.polygon or Polygon.contains(b.polygon,x,y)) then
            if self:eligible(b) then return b.key, b.owner, b end
            return
        end
    end
end

function Pointer:button(x, y, pressed)
    local id, owner = self:pick(x, y)
    local entered = self:hover(owner)
    local choose = owner and (pressed or entered and owner:property("select_on_hover"))
    return choose and id or nil, id, owner
end

return Pointer
