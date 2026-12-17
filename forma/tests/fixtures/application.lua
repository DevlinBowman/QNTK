-- Build an application-owned meter with only the public entry point. Its plain
-- drawing function also works in the host without constructing a Forma object.
local F = require("forma")

local function paint(x, y, w, h, fraction)
    local g = love.graphics
    g.setColor(0.15, 0.15, 0.15)
    g.rectangle("fill", x, y, w, h)
    g.setColor(0.3, 0.8, 0.4)
    g.rectangle("fill", x, y, fraction * w, h)
end

local function define_meter(api)
    local fill = api.visual {
        properties = { value = api.number { min = 0, max = 1, default = 1 } },
        draw = function(c) paint(0, 0, c.width, c.height, c.value) end,
    }
    return api.component {
        width = 160, height = 12,
        properties = { value = api.number { min = 0, max = 1, default = 1 } },
        body = api.part("bar", fill {
            value = api.props.value, width = api.props.width, height = api.props.height,
        }),
    }
end

local ticks = F.visual {
    properties = { value = F.number { default = 1, min = 0, max = 1 } },
    draw = function(c)
        local step = c.width / 8
        for i = 1, math.floor(c.value * 8) do
            love.graphics.rectangle("fill", (i - 1) * step, 0, step - 1, c.height)
        end
    end,
}

return { meter = define_meter(F), ticks = ticks, paint = paint }
