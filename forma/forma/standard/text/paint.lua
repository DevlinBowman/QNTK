-- Replay prepared native runs and publish their local targets. Paint-only
-- changes reuse advances, baselines, line breaks and icon placements.
local Paint = {}
local white = { 1, 1, 1, 1 }

local function set(g, color)
    g.setColor(color[1], color[2], color[3], color[4] or 1)
end

-- Reuse prepared colored tables across repaints with the same immutable ink.
local tinted = setmetatable({}, { __mode = "k" })
local function colored(run, color)
    local previous = tinted[run]
    if previous and previous.color == color then return previous.parts end
    local parts = {}
    local base = { color[1], color[2], color[3], color[4] or 1 }
    for i = 1, #run.parts, 2 do
        parts[i], parts[i + 1] = run.parts[i] or base, run.parts[i + 1]
    end
    tinted[run] = { color = color, parts = parts }
    return parts
end

local function print_run(g, run, color)
    g.setFont(run.font)
    if run.text then
        set(g, color)
        g.print(run.text, run.x, run.y)
    else
        set(g, white)
        g.print(colored(run, color), run.x, run.y)
    end
end

local function targets(c, region, data, channel)
    local key = c[channel]
    if key ~= "" then region(key, 0, 0, c.width, c.height, channel) end
    for _, b in ipairs(data.targets[channel]) do
        region(b.key, b.x + c.padding, b.y + c.padding, b.w, b.h, channel, b.id)
    end
end

function Paint.attach(model)
    local function arrange(a, plan)
        if a.props.overflow == "clip" then a:clip() end
        local data = model.open(plan)
        for i, box in ipairs(data.icons) do
            a:place(i, box.x, box.y, box.sx, box.sy)
        end
    end
    local function draw(c, region, plan)
        local g, data = love.graphics, model.open(plan)
        if c.padding > 0 then g.translate(c.padding, c.padding) end
        local ink = c.color or white
        for _, run in ipairs(data.runs) do print_run(g, run, ink) end
        for _, line in ipairs(data.underlines) do
            set(g, line.color or ink)
            g.rectangle("fill", line.x, line.y, line.w, 1)
        end
        targets(c, region, data, "hover")
        targets(c, region, data, "action")
    end
    return arrange, draw
end

return Paint
