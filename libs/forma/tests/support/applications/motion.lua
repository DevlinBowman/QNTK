-- Rebuild both a timing definition and a presentation wrapper from public
-- constructors. This consumer has no access to the scheduler or visit tree.
local F = require("forma")
local App = {}

function App.transition(spec)
    local curve = spec.ease or function(t) return t end
    return F.timing {
        duration = spec.duration,
        sample = function(start, destination, t)
            return start + (destination - start) * curve(t)
        end,
    }
end

App.layer = F.layout {
    projected = true,
    measure = function(m) return m:measure(1) end,
    arrange = function(a) a:place(1, 0, 0) end,
}

App.tile = F.visual {
    properties = { selected = false },
    width = 10, height = 8,
    draw = function(c, region)
        local g = love.graphics
        g.setColor(c.selected and 0 or 1, c.selected and 1 or 0, 0, 1)
        g.rectangle("fill", 0, 0, c.width, c.height)
        region("tile", 0, 0, c.width, c.height)
    end,
}

return App
