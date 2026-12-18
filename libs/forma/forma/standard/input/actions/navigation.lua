-- All devices address Forma's published action regions. Restrict a modal
-- to its active keys and re-resolve focus by owner, key and occurrence.
local Pointer = require("forma.standard.input.pointer.hover")
local Spatial = require("forma.standard.input.navigation")
local Navigation = {}
Navigation.__index = Navigation

function Navigation.new(ui,input,indicator)
    local pointer = Pointer.new(ui,"action")
    local nav = Spatial.new(pointer,function(item)
        return not input.enabled or input:enabled(item.key)
    end)
    return setmetatable({nav=nav,input=input,pointer=pointer,indicator=indicator},Navigation)
end

function Navigation:point(key)
    if self.input.point then self.input:point(key) end
end

function Navigation:reset()
    self.nav:focus(nil)
    self:point(nil)
end

function Navigation:scope(scope)
    if self.scopeKey then self.nav:modal(nil) end
    self.scopeKey = scope
    if scope then
        self.nav:modal(function(item) return scope[item.key]==true end)
    end
end

function Navigation:pick(x,y)
    self.pointer:refresh()
    local key,_,item = self.nav:pick(x,y)
    return key,item
end

function Navigation:home()
    local key = self.input.home and self.input:home()
    local items = self.nav:sequence()
    for _,item in ipairs(items) do
        if item.key==key then return self.nav:focus(item) end
    end
    return self.nav:focus(items[1])
end

function Navigation:focus(item)
    self.nav:focus(item)
    self:point(item and item.key)
end

function Navigation:move(action)
    local key
    if action=="next" or action=="previous" then
        key = self.nav:step(action=="previous")
    elseif not self.nav:resolve() then
        key = self:home()
    else
        key = self.nav:move(action)
    end
    self:point(key)
end

local function ring(b)
    local g = love.graphics
    local x,y,r,d = b.x+4,b.y+4,b.x+b.width-4,b.y+b.height-4
    g.push("all")
    g.setColor(.05,.15,.15)
    g.setLineWidth(5)
    g.line(x,y,r,y,r,d,x,d,x,y)
    g.setColor(1,.81,.36)
    g.setLineWidth(2.5)
    g.line(x,y,r,y,r,d,x,d,x,y)
    g.pop()
end

function Navigation:present()
    if not self.nav:resolve() then self:point(self:home()) end
    self.nav:indicator(self.indicator or {draw=ring})
end

return Navigation
