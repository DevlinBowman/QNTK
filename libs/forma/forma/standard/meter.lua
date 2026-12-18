-- Supply the standard meter as an ordinary public composition. Its drawing
-- function uses local LÖVE coordinates and has no dependency on Forma internals.
local function draw_meter(x, y, width, height, value)
    love.graphics.setColor(0.15, 0.15, 0.15)
    love.graphics.rectangle("fill", x, y, width, height)
    love.graphics.setColor(0.3, 0.8, 0.4)
    love.graphics.rectangle("fill", x, y, width * value, height)
end

return function(F)
    local P = F.props
    local Fraction = F.number { default = 1, min = 0, max = 1 }
    local Bar = F.visual {
        properties = { value = Fraction },
        draw = function(c)
            draw_meter(0, 0, c.width, c.height, c.value)
        end,
    }

    return F.component {
        properties = { value = Fraction },
        width = 160,
        height = 12,
        body = F.part("bar", Bar {
            width = P.width,
            height = P.height,
            value = P.value,
        }),
    }
end
