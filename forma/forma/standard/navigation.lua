-- Navigate published hit rectangles in spatial order. A modal filter can
-- temporarily narrow the same channel and restore its previous focus.
local Navigation = {}
Navigation.__index = Navigation
local directions = { up = {0,-1}, down = {0,1}, left = {-1,0}, right = {1,0} }

function Navigation.new(pointer, enabled)
    return setmetatable({ pointer = pointer, enabled = enabled, stack = {} }, Navigation)
end

local function valid(nav, b)
    return nav.pointer:eligible(b) and (not nav.enabled or nav.enabled(b))
        and (not nav.filter or nav.filter(b))
end

function Navigation:focus(item)
    if item and not valid(self, item) then return end
    self.current = item
    self.pointer.ui:focus(item and item.owner)
    return item and item.key, item
end

function Navigation:modal(filter)
    if filter then
        assert(type(filter) == "function")
        self.stack[#self.stack + 1] = { filter = self.filter, current = self.current }
        self.filter = filter
        self:focus(nil)
    else
        local entry = assert(table.remove(self.stack), "no modal to dismiss")
        self.filter = entry.filter
        self.current = entry.current
        return self:focus(self:resolve())
    end
end

function Navigation:resolve()
    self.pointer:refresh()
    local old = self.current
    if not old then return end
    for _, b in ipairs(self.pointer.items) do
        if b.owner == old.owner and b.key == old.key and b.occurrence == old.occurrence and valid(self,b) then
            return b
        end
    end
end

local function score(a, b, dir)
    if not a then return b.y, b.x end
    local dx = b.x - a.x + (b.width - a.width) / 2
    local dy = b.y - a.y + (b.height - a.height) / 2
    local forward = dx * dir[1] + dy * dir[2]
    if forward <= 0 then return end
    local lateral = math.abs(dx * dir[2] - dy * dir[1])
    return forward + lateral * 2, lateral
end

function Navigation:move(direction)
    local dir = assert(directions[direction], "unknown navigation direction")
    local a, best, low, tie = self:resolve()
    for _, b in ipairs(self.pointer.items) do
        if valid(self,b) then
            local cost, second = score(a, b, dir)
            if cost and (not low or cost < low or cost == low and second < tie) then
                best, low, tie = b, cost, second
            end
        end
    end
    return self:focus(best or a)
end

function Navigation:activate()
    return self:focus(self:resolve())
end

function Navigation:pick(x,y)
    local key, owner, b = self.pointer:pick(x,y)
    if b and valid(self,b) then return key, owner, b end
end

require("forma.standard.input.focus")(Navigation, valid)
return Navigation
