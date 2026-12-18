-- Match occurrences by application key across structural edits. Start from
-- the last visible pose even when a previous relocation is still in flight.
local Reflow = {}

function Reflow.capture(visits)
    local result = {}
    for key, visit in pairs(visits) do
        if visit:alive() then result[key] = visit:bounds("presented") end
    end
    return result
end

local function place(visit, axis, delta)
    visit:cancel(axis)
    visit:set(axis, delta)
    visit:settle(axis)
    visit:set(axis, 0)
end

local function move(visit, before)
    local current = visit:bounds("presented")
    local localBox = visit:bounds()
    if localBox.width <= 0 or localBox.height <= 0 or current.width <= 0 or current.height <= 0 then return end
    local scale = visit:presented("scale")
    local sx = current.width / (localBox.width * scale)
    local sy = current.height / (localBox.height * scale)
    local dx = visit:presented("offset_x") + (before.x-current.x) / sx
    local dy = visit:presented("offset_y") + (before.y-current.y) / sy
    place(visit,"offset_x",dx)
    place(visit,"offset_y",dy)
end

function Reflow.apply(previous, visits, options)
    options = options or {}
    for key, visit in pairs(visits) do
        local from = previous[key] or options.origin
        if options.reduced then
            place(visit,"offset_x",0)
            place(visit,"offset_y",0)
        elseif from then move(visit, from) end
    end
end

return Reflow
