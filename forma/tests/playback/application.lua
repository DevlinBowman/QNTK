-- Application-authored motion uses only the public API. These definitions
-- deliberately share no implementation with the bundled constructors.
local F = require("forma")
local App = {}

function App.frames(input)
    local times = {}
    for key, frame in pairs(input.marks or {}) do times[key] = input.interval * (frame - 1) end
    local frames = input.count
    return F.clip {
        duration = input.interval * frames, step = input.interval, loop = input.loop,
        clock = input.clock, marks = times,
        sample = function(t)
            for i = 1, frames - 1 do
                if t < i / frames then return { frame = i } end
            end
            return { frame = frames }
        end,
    }
end

function App.tween(input)
    local a, b, field = input.from, input.to, input.property
    return F.clip {
        duration = input.duration, marks = input.marks, clock = input.clock,
        sample = function(t) return { [field] = (1 - t) * a + t * b } end,
    }
end

App.effect = F.visual {
    width = 10, height = 8,
    properties = { frame = 1, impact = -1, rise = -1 },
    draw = function(c)
        love.graphics.rectangle("fill", 0, 0, c.frame, c.height)
    end,
}

function App.badge(api, target)
    local Arrive = api.tween { property = "offset_y", from = 12, to = 0,
        duration = 0.5, marks = { landed = 0.45 } }
    local Quick = Arrive:extend { duration = 0.25, marks = { landed = 0.2 } }
    local entry = Quick { target = target }
    local Glow = api.tween { property = "scale", from = 1, to = 2, duration = 0.2 }
    return F.parallel { entry, F.after(entry:mark("landed"), Glow { target = target }) }
end

return App
