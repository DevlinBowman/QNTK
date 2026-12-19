-- Hand the foreground piece from pointer capture to optional one-shot
-- playback. Its original square remains available for layout and picking.
local F = require("forma")
local space = require("forma.prefabs.spatial")
local feel = require("ui.motion.profile")
local rebound = require("ui.motion.rebound")
local Pickup = {}
local miss = "rejected_drop"

local function active(input)
    local flight = input.flight
    return flight and flight.decision==input.match.decision and not input.move.selected
        and flight.run:status()=="playing"
end

local function retire(input)
    if not input.flight then return end
    local flight = input.flight
    if flight.run:cancel() and flight.visual:alive() then
        -- Cancellation retains the last published pose. A later pickup
        -- must not inherit the previous piece's half-completed squash.
        flight.visual:set("scaleX",1)
        flight.visual:set("scaleY",1)
    end
    input.flight = nil
end

function Pickup.current(input,c)
    if input.pickup then return input.move.selected,input.pickup end
    if not active(input) then return end
    local flight = input.flight
    if not c then return flight.source end
    -- A row need not span an integral number of fitted sprite pixels.
    -- Snap relative to the nearer landing so the last falling frame
    -- and the compression agree, and the return lines up with home.
    local home,contact = flight.home,flight.contact
    local nearer = math.abs(c.y-contact.y)<math.abs(c.y-home.y) and contact or home
    return flight.source,{
        x=c.x,y=c.y,angle=c.angle,scale=c.scale,u=.5,v=.5,
        startX=home.x,startY=nearer.y,
        scaleX=c.scaleX,scaleY=c.scaleY,pivotX=c.pivotX,pivotY=c.pivotY,
    }
end

function Pickup.attach(cell,input)
    local drag = F.drag {
        anchor="grab",behaviors=feel.held,
        present=function(pose)
            if pose and not input.pickup then
                retire(input)
                pose.origin = space.capture(pose.owner)
            end
            input.pickup = pose
        end,
    }
    return F.attach(F.draggable(cell,drag),miss,feel.miss)
end

function Pickup.bind(input,root,playMotion,footprint)
    function input:rejectedDrop(source,pose)
        if not pose then return end
        local visual = root:part("held")
        local use,id = rebound(self,visual,source,pose,footprint)
        playMotion(source.owner,miss,use,function(run)
            self.flight = {source=id,decision=self.match.decision,run=run,visual=visual,
                home=space.center(use.to),contact=use.against}
        end)
    end
    return function()
        if input.flight and not active(input) then retire(input) end
    end
end

return Pickup
