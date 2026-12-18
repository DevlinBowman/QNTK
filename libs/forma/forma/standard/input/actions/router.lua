-- Coordinate one mounted screen. A publication or modal change
-- retires old captures before another device can act on the new interface.
local Devices = require("forma.standard.input.actions.devices")
local Gesture = require("forma.standard.input.actions.gesture")
local Navigation = require("forma.standard.input.actions.navigation")
local Router = {}
Router.__index = Router
local travel = {up=true,down=true,left=true,right=true,next=true,previous=true}

function Router.new(ui,input,profile,publication)
    input = input or {}
    local focus = Navigation.new(ui,input,profile and profile.indicator)
    local self = setmetatable({input=input,publication=publication,focus=focus},Router)
    self.devices = Devices.new(profile,function(...) self:dispatch(...) end)
    self.gesture = Gesture.new(focus,self.devices.profile)
    return self
end

function Router:sync()
    if self.closed or self.suspended then return false end
    local input = self.input
    local revision = self.publication and self.publication()
    if self.revision~=revision then
        self.revision,self.ready = revision,false
        self.gesture:cancel()
        self.devices:reset()
        if input.clear then input:clear() end
        if input.sync then input:sync() end
        self.focus:reset()
    end
    local scope = input.scope and input:scope()
    if self.focus.scopeKey~=scope then
        self.gesture:cancel()
        self.devices:reset()
        self.focus:scope(scope)
        self.ready = false
    end
    return self.ready
end

function Router:present()
    self.focus.pointer:refresh()
    self.gesture:verify()
    self.ready = true
    if self.navigating and not self.suspended then self.focus:present() end
end

function Router:cancel()
    self.gesture:cancel()
    self.devices:reset()
    if self.input.clear then self.input:clear() end
    self:sync()
end

function Router:blur()
    self:cancel()
    self.navigating = false
    self.focus:reset()
end

function Router:focusChanged(active)
    if not active then self:blur() end
    self.suspended = not active
end

function Router:press(device,owner,key,shift)
    if not self:sync() then return end
    local held = self.gesture.active
    if held and held.owner~=owner then return end
    self.devices:press(device,owner,key,shift)
end

function Router:axis(pad,axis,value)
    if not self:sync() then return end
    local held = self.gesture.active
    if held and held.owner~=pad then return end
    self.devices:axis(pad,axis,value)
end

local function center(item)
    return item.x+item.width/2,item.y+item.height/2
end

function Router:dispatch(action,owner,key)
    if action=="cancel" then return self:cancel() end
    if not self:sync() then return end
    local held = self.gesture.active
    if held and held.owner~=owner then return end
    self.navigating = true
    local nav = self.focus.nav
    if travel[action] then
        self.focus:move(action)
        local item = nav:resolve()
        if held and item then self.gesture:move(center(item)) end
        return
    end
    local item = nav:resolve()
    if not item then
        self.focus:point(self.focus:home())
        item = nav:resolve()
    end
    if item then self.gesture:start(action,owner,key,item,center(item)) end
end

function Router:release(owner,key)
    self.devices:release(owner,key)
    if not self:sync() then return end
    local item = self.focus.nav:resolve()
    if item then self.gesture:finish(owner,key,center(item)) end
    self:sync()
end

function Router:update(dt)
    if not self:sync() then return end
    self.devices:update(dt)
    local held = self.gesture.active
    if held then self.gesture:move(held.x,held.y,dt) end
end

function Router:pointer(device,owner,key,phase,x,y)
    if not self:sync() then return end
    local held = self.gesture.active
    if held and held.owner~=owner then return end
    if phase=="release" and not held then return end
    local action = self.devices.profile[device][key]
    if phase=="press" and not action then return end
    if phase=="press" and action=="cancel" then return self:cancel() end
    self.devices:use(owner)
    self.navigating = false
    local _,item = self.focus:pick(x,y)
    if phase=="press" then
        if not item and self.focus.scopeKey then return self:cancel() end
        self.gesture:start(action,owner,key,item,x,y,true)
    elseif phase=="move" then
        self.gesture:move(x,y,0)
    end
    self.focus:focus(item)
    if phase=="release" then self.gesture:finish(owner,key,x,y) end
    self:sync()
end

function Router:leave()
    if self.devices.owner~="mouse" then return end
    if self.gesture.active then self:cancel() end
    self.focus:reset()
end

function Router:remove(owner)
    local held = self.gesture.active
    if self.devices:remove(owner) or (held and held.owner==owner) then self:blur() end
end

function Router:close()
    if self.closed then return end
    self:blur()
    self.closed = true
end

return Router
