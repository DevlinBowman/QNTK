-- A four-frame fixture emits a cue halfway through the sheet. Two
-- reactions share one target and advance on the independent flow clock.
local F = require("forma")
local App = require("tests.support.applications.playback")
local T = require("tests.support.assertions")
local profile = { frames = { duration = 0.25, count = 4 } }
local feedback = { duration = 0.46 }
local cue = { cue = "impact", frame = 3 }
local function near(a, b) assert(math.abs(a - b) < 1e-9, a .. " expected " .. b) end

local function strike(api, target)
    local Sheet = api.frames {
        clock = "sheet", interval = profile.frames.duration, count = profile.frames.count,
        marks = { [cue.cue] = cue.frame },
    }
    local function reaction(name)
        return api.tween { property = name, from = 0, to = 1, clock = "flow",
            duration = feedback.duration } { target = target }
    end
    local swipe = Sheet { target = target }
    return F.parallel {
        swipe, F.after(swipe:mark(cue.cue), F.parallel { reaction("impact"), reaction("rise") }),
    }
end

local function reference(api, speed, steps, frame, elapsed)
    local ui, target = T.mount(App.effect {})
    local player, evidence = F.player(ui), {}
    player:set_rate("flow", speed)
    local run = player:play(strike(api, target), { owner = target, occurrence = evidence })
    for _, dt in ipairs(steps) do player:advance(dt) end
    player:draw()
    player:draw()
    assert(target:property("frame") == frame)
    local cues = player:drain()
    if elapsed then
        assert(#cues == 1 and cues[1].name == cue.cue and cues[1].time == 0.5)
        assert(cues[1].run == run and cues[1].occurrence == evidence and cues[1].target == target)
        near(target:property("impact"), math.min(1, elapsed / feedback.duration))
        near(target:property("rise"), target:property("impact"))
    else
        assert(#cues == 0 and target:property("impact") == -1)
    end
    player:advance(2)
    assert(run:status() == "finished" and not run:cancel())
    assert(#player:drain() == (elapsed and 0 or 1))
end

local function domains(api)
    local ui, row = T.mount(F.row { App.effect {}, App.effect {} })
    local a, b = row:child(1), row:child(2)
    local p = F.player(ui)
    p:set_rate("sheet", 0)
    p:play(strike(api, a), { owner = a })
    p:advance(10)
    assert(a:property("frame") == 1 and #p:drain() == 0)
    p:set_rate("sheet", 1)
    p:advance(0.25)
    local second = p:play(strike(api, b), { owner = b })
    p:set_rate("sheet", 2)
    p:set_rate("flow", 0)
    p:advance(0.2)
    assert(#p:drain() == 1 and b:property("impact") == -1 and a:property("impact") == 0)
    p:set_rate("flow", 2)
    p:advance(0.1)
    near(a:property("impact"), 0.2 / feedback.duration)
    near(b:property("impact"), 0.1 / feedback.duration)
    assert(p:drain()[1].run == second)
    p:reset()
    assert(second:status() == "cancelled" and p:stats().active == 0)
end

-- Deduplication belongs to this detached delivery batch. Two targets share
-- one occurrence, and a later occurrence may reuse the same target.
local function deliveries(api)
    local ui, row = T.mount(F.row { App.effect {}, App.effect {} })
    local p, seen = F.player(ui), {}
    local function deliver(occurrence, target)
        local batch = seen[occurrence] or {}
        if batch[target] then return end
        batch[target] = p:play(strike(api, target), { owner = row, occurrence = occurrence, lane = target })
        seen[occurrence] = batch
    end
    local a, b = row:child(1), row:child(2)
    deliver(1, a)
    deliver(1, b)
    deliver(2, a)
    p:advance(2)
    deliver(1, a)
    local cues = p:drain()
    assert(#cues == 3 and cues[1].target == a and cues[2].target == b)
    assert(cues[3].occurrence == 2 and cues[3].time == 1.5 and p:stats().active == 0)
end

return function(api)
    reference(api, 1, { 0.499 }, 2)
    reference(api, 1, { 0.499, 0.001 }, 3, 0)
    reference(api, 1, { 0.65 }, 3, 0.15)
    reference(api, 2, { 0.65 }, 3, 0.30)
    reference(api, 2, { 0.5, 0.15 }, 3, 0.30)
    reference(api, 1, { 2 }, 4, 1.5)
    domains(api)
    deliveries(api)
end
