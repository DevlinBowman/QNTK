-- Track the active device by its actual handle. Only directional input
-- repeats. A new owner, disconnect or focus loss retires held input.
local Profile = require("forma.standard.input.actions.profile")
local Devices = {}
Devices.__index = Devices
local direction = {left=true,right=true,up=true,down=true}

function Devices.new(spec,dispatch)
    return setmetatable({profile=Profile.new(spec),dispatch=dispatch,pads={}},Devices)
end

function Devices:reset()
    self.held,self.owner = nil,nil
    self.pads = {}
end

function Devices:use(owner)
    if owner==self.owner then return end
    self.held = nil
    self.owner = owner
end

function Devices:send(owner,key,action)
    self:use(owner)
    if direction[action] then
        self.held = {key=key,action=action,remaining=self.profile.delay}
    end
    self.dispatch(action,owner,key)
end

function Devices:press(device,owner,key,shift)
    local action = self.profile[device][key]
    if not action then return end
    if action=="next" and shift then action="previous" end
    self:send(owner,key,action)
end

function Devices:release(owner,key)
    if owner==self.owner and self.held and self.held.key==key then self.held = nil end
end

function Devices:update(dt)
    local held = self.held
    if not held then return end
    held.remaining = held.remaining-dt
    if held.remaining>0 then return end
    held.remaining = self.profile.interval
    self.dispatch(held.action,self.owner,held.key)
end

local function heading(pad,profile)
    local x,y = math.abs(pad.x),math.abs(pad.y)
    if math.max(x,y)<=profile.release then return nil end
    if math.max(x,y)<profile.threshold then return pad.direction end
    if x>y then return pad.x>0 and "right" or "left" end
    return pad.y>0 and "down" or "up"
end

function Devices:axis(owner,axis,value)
    local stick = self.profile.stick
    if axis~=stick.."x" and axis~=stick.."y" then return end
    local pad = self.pads[owner] or {x=0,y=0}
    self.pads[owner] = pad
    pad[axis:sub(-1)] = value
    local nextDirection = heading(pad,self.profile)
    if pad.direction==nextDirection then return end
    pad.direction = nextDirection
    if nextDirection then self:send(owner,"stick",nextDirection)
    else self:release(owner,"stick") end
end

function Devices:remove(owner)
    self.pads[owner] = nil
    if self.owner~=owner then return false end
    self.held,self.owner = nil,nil
    return true
end

return Devices
