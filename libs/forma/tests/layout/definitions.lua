-- Independent application layouts and a composed readout. This module uses
-- only the public entry point and counts its own callbacks outside the engine.
local F = require("forma")
local M = {}

function M.row(count)
    return F.layout {
        properties = { gap = F.number { default = 0, min = 0 } },
        measure = function(m)
            count.measure = count.measure + 1
            local width, height = 0, 0
            for i = 1, m.count do
                local w, h = m:measure(i)
                width = width + w
                height = math.max(height, h)
            end
            return width + math.max(0, m.count - 1) * m.props.gap, height
        end,
        arrange = function(a)
            count.arrange = count.arrange + 1
            local x = 0
            for i = 1, a.count do
                local w = a:size(i)
                a:place(i, x, 0)
                x = x + w + a.props.gap
            end
        end,
    }
end

M.Spread = F.layout {
    properties = { step = F.number { default = 48, min = 0 } },
    measure = function(m)
        if m.count == 0 then return 0, 0 end
        local w, h = m:measure(1)
        for i = 2, m.count do
            local iw, ih = m:measure(i)
            assert(iw == w and ih == h, "Spread requires equal item sizes")
        end
        return w + (m.count - 1) * m.props.step, h
    end,
    arrange = function(a)
        if a.count == 0 then return end
        local w = a:size(1)
        local room = math.max(0, a.width - w)
        local step = math.min(a.props.step, room / math.max(1, a.count - 1))
        for i = 1, a.count do a:place(i, (i - 1) * step, 0) end
    end,
}

M.Small = F.meter:extend { width = 80, height = 6 }

function M.readout(Row)
    local P = F.props
    local Fraction = F.number { min = 0, max = 1, default = 1 }
    return F.component {
        properties = {
            amount = Fraction, reserve = Fraction,
            spacing = F.number { default = 8, min = 0 },
        },
        body = Row {
            gap = P.spacing,
            F.part("main", F.meter { value = P.amount }),
            F.part("reserveBar", M.Small { value = P.reserve }),
        },
    }
end

return M
