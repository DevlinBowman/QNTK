-- Record external texture, paint and font activity as well as player work.
-- Drawing the root still composites each retained surface on every pass.
local F = require("forma")
local T = require("tests.support.assertions")
local Fixture = require("tests.support.graphics.text")
local App = require("tests.support.applications.playback")

local function board(font)
    local cards = {}
    for i = 1, 120 do
        cards[i] = F.layer { body = F.bake(F.text { text = "Guard", font = font, hover = "guard" }) }
    end
    cards[121] = F.bake(App.effect {})
    return F.column { children = cards }
end

local function sprite(api, p, ui, target)
    local Loop = api.frames { count = 4, interval = 0.25, loop = true, clock = "icons" }
    local run = p:play(Loop { target = target }, { owner = target })
    local start, before = p:stats(), ui:stats()
    for i = 1, 120 do
        assert(p:advance(1 / 120) == (i % 30 == 0 and 1 or 0))
        p:draw()
    end
    assert(p:stats().wakeups == start.wakeups + 4 and p:stats().writes == start.writes + 4)
    assert(ui:stats().paints == before.paints + 4 and ui:stats().bakes == before.bakes + 4)
    assert(target:property("frame") == 1)
    p:set_rate("icons", 0)
    local wakes = p:stats().wakeups
    for _ = 1, 120 do assert(p:advance(1 / 120) == 0) end
    assert(p:stats().wakeups == wakes and run:explain().nodes[1].blocked == "paused")
    p:set_rate("icons", 1)
    p:advance(100.5)
    assert(target:property("frame") == 3 and run:cancel())
    assert(p:advance(10) == 0)
end

local function sleepers(api)
    local items = {}
    for i = 1, 120 do items[i] = App.effect {} end
    local ui, row = T.mount(F.row { children = items })
    local p, runs = F.player(ui), {}
    for i = 1, 120 do
        local Loop = api.frames { count = 4, interval = 121 - i, loop = true }
        runs[i] = p:play(Loop { target = row:child(i) }, { owner = row })
    end
    for i = 1, 119, 2 do runs[i]:cancel() end
    local before = p:stats().wakeups
    assert(p:advance(1) == 1 and p:stats().wakeups == before + 1)
    assert(row:child(120):property("frame") == 2 and p:stats().active == 60)
    assert(p:advance(2) == 2 and row:child(118):property("frame") == 2)
    p:reset()
    assert(p:advance(500) == 0 and p:stats().active == 0)
end

local function boundaries(api)
    for _, step in ipairs({ 1 / 30, 1 / 24, 0.1, 0.2, 0.07 }) do
        local ui, target = T.mount(App.effect {})
        local p = F.player(ui)
        p:advance(15)
        local Loop = api.frames { count = 7, interval = step, loop = true }
        local run = p:play(Loop { target = target }, { owner = target })
        for i = 1, 1000 do
            assert(p:advance(step) == 1, "missed wakeup " .. i .. " at interval " .. step)
            assert(target:property("frame") == i % 7 + 1, "incorrect frame " .. i)
        end
        assert(run:cancel() and p:stats().wakeups == 1001)
    end
end

return function(api)
    boundaries(api)
    sleepers(api)
    local g, font = Fixture.graphics(), Fixture.font(12)
    local ui, root = T.mount(board(font))
    local p = F.player(ui)
    p:draw()
    local start, calls, text = ui:stats(), font.calls, F.text_stats()
    assert(start.pixels == 120 * 30 * 12 + 10 * 8)
    for _ = 1, 120 do
        assert(p:advance(1 / 120) == 0)
        p:draw()
    end
    assert(p:stats().wakeups == 0 and ui:stats().reuses == 121 * 120)
    local card = root:child(60)
    local Move = api.tween { property = "offset_x", duration = 1, from = 0, to = 120 }
    local run = p:play(Move { target = card }, { owner = card })
    for i = 1, 120 do
        assert(p:advance(1 / 120) == 1)
        p:draw()
        assert(math.abs(g.draws[#g.draws - 61].x - i) < 1e-8)
    end
    assert(run:status() == "finished" and p:stats().writes == 120)
    assert(ui:stats().paints == start.paints and ui:stats().bakes == start.bakes)
    sprite(api, p, ui, root:child(121))
    for _, key in ipairs({ "solves", "measures", "arrangements", "canvases", "pixels" }) do
        assert(ui:stats()[key] == start[key], key)
    end
    assert(font.calls == calls and g.count == 120 and g.created == 121)
    for key, value in pairs(F.text_stats()) do assert(value == text[key], key) end
    assert(#g.draws == 121 * 361)
    ui:release_bakes()
    assert(g.released == 121)
end
