-- Mount a Forma layout in a logical viewport. Drawing and action picking
-- use the same transform, including after a resize or letterboxing.
local love = assert(rawget(_G,"love"),"QNTK desktop controls require the LÖVE runtime")
local F = require("forma")
local Router = require("qntk.input.router")
local Screen = {}
Screen.__index = Screen

local function frame(layout)
    local w,h = love.graphics.getDimensions()
    local scale = math.min(w/layout.width,h/layout.height)
    local x = (w-layout.width*scale)/2+(layout.x or 0)*scale
    local y = (h-layout.height*scale)/2+(layout.y or 0)*scale
    return x,y,scale
end

-- A named clip follows its mounted part. Forma retires it with the visit.
local function playback(ui,root,layout)
    if not layout.animations and not layout.playback then return end
    local player = F.player(ui)
    for name,clip in pairs(layout.animations or {}) do
        local target = root:part(name)
        player:play(clip {target=target},{owner=target})
    end
    if layout.playback then
        local function viewport() return frame(layout) end
        -- Resolve the current attachment at each use. Only the presentation
        -- callback receives the new run, independent of the triggering input.
        local function playMotion(owner,name,use,present)
            local recipe = owner:behavior(name)
            if not recipe then return end
            local run = player:play(recipe(use),{owner=owner})
            if present then present(run) end
            return run
        end
        return player,layout.playback(root,player,viewport,playMotion)
    end
    return player
end

function Screen:update(dt)
    self.router:update(dt)
    if not self.player then return end
    if self.layout.animationRate then
        self.player:set_rate("motion",self.layout.animationRate())
    end
    self.player:advance(dt)
    if self.afterAdvance then self.afterAdvance() end
end

function Screen:viewport()
    return frame(self.layout)
end

function Screen:draw()
    self.router:sync()
    local g = love.graphics
    local x,y,scale = self:viewport()
    g.push("all")
    g.translate(x,y)
    g.scale(scale,scale)
    if self.layout.underlay then self.layout.underlay() end
    self.ui:draw()
    self.router:present()
    g.pop()
end

function Screen:localPoint(x,y)
    local left,top,scale = self:viewport()
    return (x-left)/scale,(y-top)/scale
end

function Screen:hit(x,y,channel)
    local u,v = self:localPoint(x,y)
    return self.ui:hit(u,v,channel)
end

function Screen:pointer(device,owner,key,phase,x,y)
    self.router:pointer(device,owner,key,phase,self:localPoint(x,y))
end

function Screen:point(x,y)
    self:pointer("mouse","mouse",1,"move",x,y)
end

function Screen:press(x,y)
    self:pointer("mouse","mouse",1,"press",x,y)
    self:pointer("mouse","mouse",1,"release",x,y)
end

function Screen:leave() self.router:leave() end
function Screen:cancel() self.router:cancel() end

function Screen:close()
    self.router:close()
    self.ui:unmount()
    self.player,self.afterAdvance = nil,nil
end

return function(layout,profile)
    assert(layout.width>0 and layout.height>0,"expected positive logical dimensions")
    local ui = F.new()
    local router = Router.new(ui,layout,profile)
    local root = ui:mount(layout.body)
    local player,afterAdvance = playback(ui,root,layout)
    return setmetatable({
        layout=layout,ui=ui,input=router.input,router=router,player=player,afterAdvance=afterAdvance,
    },Screen)
end
