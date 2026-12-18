-- Find the next horizontal grid line beneath the released artwork.
-- Empty squares catch a piece too. Only its foreground visual travels.
local space = require("forma.prefabs.spatial")
local Keys = require("ui.keys")
local feel = require("ui.motion.profile")

local function landing(from,home,feet)
    local s,c = math.sin(from.angle),math.cos(from.angle)
    local edge = s<0 and feet.left or feet.right
    local depth = (c*feet.depth+math.abs(s)*edge)*from.scale
    local bottom = space.offset(from,0,math.max(feet.depth,depth))
    local line = space.nextRow(bottom,home)
    -- The piece straightens and returns to normal size on the way down.
    return space.offset(line,0,-feet.depth)
end

local function path(visual,from,hit,home)
    local center = space.center(home)
    local distance = space.distance(hit,home)
    local rise = home.height*feel.clearance+distance*feel.extraRise
    local ceiling = math.min(hit.y,center.y)
    return {
        target=visual,from=from,against=hit,to=home,
        turns=center.x<hit.x and -1 or 1,
        peak=math.min(ceiling,math.max(home.height*feel.ceiling,ceiling-rise)),
        inputs={squares=distance/home.width},
    }
end

return function(input,visual,source,pose,footprint)
    local id = Keys.value(source.key)
    local home = pose.origin
    local from = space.reanchor(pose,home,.5,.5)
    local hit = landing(from,home,footprint(input.guide.pieces[id]))
    return path(visual,from,hit,home),id
end
