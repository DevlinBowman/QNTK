-- Capture only the waits present in the latest successful window draw.
-- The host acknowledges this exact set after submitting the intended view.
local Timeline = require("forma.standard.playback.execution.timeline")
local Submission = {}

local function visible(target, g)
    local b = target:visible_bounds()
    if not b then return false end
    if not g.getDimensions then return true end
    local width, height = g.getDimensions()
    local left, top, right, bottom = 0, 0, width, height
    if g.getScissor then
        local x, y, w, h = g.getScissor()
        if x then
            left, top = math.max(0, x), math.max(0, y)
            right, bottom = math.min(width, x + w), math.min(height, y + h)
        end
    end
    local x, y = g.transformPoint(b.x, b.y)
    local x2, y2 = g.transformPoint(b.x + b.width, b.y + b.height)
    return math.max(x, left) < math.min(x2, right) and math.max(y, top) < math.min(y2, bottom)
end

function Submission.draw(p)
    p.frame = nil
    p.ui:draw()
    if not next(p.views) then return end
    local g = love.graphics
    if g.getCanvas and g.getCanvas() then return end
    local frame = {}
    for node in pairs(p.views) do
        if visible(node.item.target, g) then frame[node] = true end
    end
    if not next(frame) then return end
    p.frame = frame
    frame.id = {}
    return frame.id
end

function Submission.acknowledge(p, receipt)
    local frame = p.frame
    if not frame or frame.id ~= receipt then return false end
    p.frame, frame.id = nil, nil
    local released = false
    for node in pairs(frame) do
        if p.views[node] then
            node.submitted, released = true, true
            Timeline.enqueue(p, node, p.now)
        end
    end
    return released
end

return Submission
