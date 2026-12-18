-- Compose a named menu from public Forma declarations. The headless face
-- records only what this experiment needs to compare paint and input.
local F = require("forma")
local Theme = require("ui.love.theme")
local P = F.props
local Face = F.visual {
    properties = { key = "", label = "", ink = "text" },
    draw = function(c, region)
        local color = assert(Theme[c.ink])
        love.graphics.setColor(color[1], color[2], color[3], color[4])
        love.graphics.print(c.label, 0, 0)
        region(c.key, 0, 0, c.width, c.height, "hover")
        region(c.key, 0, 0, c.width, c.height, "action")
    end,
}

local Button = F.component {
    properties = { key = "", label = "", ink = "text" },
    body = F.layer {
        hit = "layout",
        body = F.part("face", F.bake(Face {
            width = P.width, height = P.height, key = P.key, label = P.label, ink = P.ink,
        })),
    },
}

return function(items, keyOf, width, gap)
    local rows = {}
    for i, item in ipairs(items) do
        local key = keyOf(item)
        rows[i] = F.key(key, Button {
            key = key, label = item.label, ink = P.ink, width = width, height = P.row_height,
        })
    end
    return F.component {
        properties = { row_height = F.number { min = 1, default = 1 }, ink = "text" },
        body = F.part("rows", F.column { gap = gap, children = rows }),
    }
end
