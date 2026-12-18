-- Verify retained work with 120 separately baked cards and a single edit.
-- Also check immutable preparation reuse across mounts, independent of paint.
local F = require("forma")
local S = require("tests.support.graphics.text")
local T = require("tests.support.assertions")

local function same(a, b)
    for key, value in pairs(a) do assert(b[key] == value, key) end
end

return function()
    local g, font, calls = S.graphics(), S.font(10), 0
    local function mark(_, marks)
        calls = calls + 1
        marks:apply(1, 4, F.span, { hover = "term" })
    end
    local Card = F.bake(F.component {
        properties = { prose = "" },
        body = F.part("body", F.text { font = font, annotate = mark, width = 120, text = F.props.prose }),
    })
    local items = {}
    for i = 1, 120 do items[i] = Card { prose = "Gain " .. i .. " points" } end
    local ui, list = T.mount(F.column { children = items })
    local first = list:child(1)
    ui:draw()
    local counter, cold = font.calls, F.text_stats()
    assert(calls == 120 and ui:stats().bakes == 120)
    local twin = T.mount(items[1])
    twin:draw()
    same(cold, F.text_stats())
    for frame = 1, 120 do
        first:set("prose", "Gain 1 points")
        ui:draw()
        assert(ui:hit(1, 1) == "term")
    end
    local stats = ui:stats()
    assert(stats.solves == 1 and stats.picks == 1 and stats.measures == 121)
    assert(stats.bakes == 120 and stats.reuses == 14400 and g.count == 121)
    assert(calls == 120 and font.calls == counter)
    same(cold, F.text_stats())
    first:set("prose", "Gain 9 more points")
    ui:draw()
    local warm, work = ui:stats(), F.text_stats()
    assert(warm.bakes == 121 and warm.reuses == 14519 and warm.measures == 122)
    assert(calls == 121 and work.flows == cold.flows + 1 and work.shapes == cold.shapes + 1)
    local _, fresh = T.mount(Card { prose = "Gain 9 more points" })
    assert(first:part("body"):measurement().lines[1].text == fresh:part("body"):measurement().lines[1].text)
end
