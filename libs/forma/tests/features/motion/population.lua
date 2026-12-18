-- Exercise 120 independent baked text visits. A sampler counter, font calls
-- and recorded Canvas draws verify the runtime counters from outside Forma.
local F = require("forma")
local T = require("tests.support.assertions")
local Fixture = require("tests.support.graphics.text")

local function population(font, count)
    local timing = F.timing { duration = 1, sample = function(a, b, t)
        count.calls = count.calls + 1
        return a + (b - a) * t
    end }
    local Card = F.layer:extend { transitions = { offset_x = timing } }
    local label = F.text { text = "Guard", font = font, hover = "guard" }
    local items = {}
    for i = 1, 120 do items[i] = F.key(tostring(i), Card { body = label }) end
    return F.bake(F.column { children = items })
end

local function stable(ui, initial, text, g, font, calls)
    local now = ui:stats()
    for _, key in ipairs { "visits", "contexts", "solves", "measures", "arrangements",
        "bakes", "paints", "pixels", "canvases" } do
        assert(now[key] == initial[key], key)
    end
    assert(g.created == 120 and g.count == 120 and font.calls == calls)
    for key, value in pairs(F.text_stats()) do assert(value == text[key], key) end
end

return function()
    local g, font, count = Fixture.graphics(), Fixture.font(12), { calls = 0 }
    local ui, list = T.mount(population(font, count))
    ui:draw()
    local card = list:item("60")
    local start, text, calls = ui:stats(), F.text_stats(), font.calls
    assert(start.bakes == 120 and start.paints == 120)
    for _ = 1, 120 do
        for i = 1, 120 do list:child(i):set("offset_x", 0) end
        assert(ui:advance(1/120) == 0)
        ui:draw()
        assert(ui:hit(1, 1) == "guard")
    end
    assert(count.calls == 0 and ui:stats().picks == 1 and ui:stats().reuses == 14400)
    stable(ui, start, text, g, font, calls)
    card:set("offset_x", 120)
    for i = 1, 120 do
        card:set("offset_x", 120)
        assert(ui:advance(1/120) == 1)
        ui:draw()
        local draw = g.draws[#g.draws - 60]
        assert(math.abs(draw.x - i) < 1e-8 and draw.canvas == g.draws[60].canvas)
        assert(ui:hit(i + 1, 709) == "guard")
    end
    local stats = ui:stats()
    assert(stats.samples == 120 and stats.active == 0 and stats.starts == 1)
    assert(stats.reuses == 28800 and count.calls == 119 and ui:advance(1) == 0)
    stable(ui, start, text, g, font, calls)
    ui:release_bakes()
    assert(g.released == 120 and ui:stats().pixels == 0)
end
