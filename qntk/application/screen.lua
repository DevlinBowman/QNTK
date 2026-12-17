-- Mount a Forma layout in a logical viewport. Drawing and action picking
-- use the same transform, including after a resize or letterboxing.
local love = assert(rawget(_G,"love"),"QNTK desktop controls require the LÖVE runtime")
local F = require("forma")
local Screen = {}
Screen.__index = Screen

local function frame(layout)
    local w,h = love.graphics.getDimensions()
    local scale = math.min(w/layout.width,h/layout.height)
    local x = (w-layout.width*scale)/2+(layout.x or 0)*scale
    local y = (h-layout.height*scale)/2+(layout.y or 0)*scale
    return x,y,scale
end

function Screen:draw()
    local g = love.graphics
    local x,y,scale = frame(self.layout)
    g.push("all")
    g.translate(x,y)
    g.scale(scale,scale)
    if self.layout.underlay then self.layout.underlay() end
    self.ui:draw()
    g.pop()
end

local function hit(screen,x,y)
    local left,top,scale = frame(screen.layout)
    return screen.ui:hit((x-left)/scale,(y-top)/scale,"action")
end

function Screen:point(x,y)
    if self.input.point then self.input:point(hit(self,x,y)) end
end

function Screen:press(x,y)
    local id = hit(self,x,y)
    if id and self.input.activate then self.input:activate(id) end
end

function Screen:leave()
    if self.input.point then self.input:point(nil) end
end

function Screen:cancel()
    if self.input.clear then self.input:clear() end
end

function Screen:close() self.ui:unmount() end

return function(layout)
    assert(layout.width>0 and layout.height>0,"expected positive logical dimensions")
    local ui = F.new()
    ui:mount(layout.body)
    return setmetatable({layout=layout,ui=ui,input=layout.input or {}},Screen)
end
