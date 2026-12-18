-- Exercise choreography outside Battle. A badge lands before its glow ends
-- and notifications sharing a slot queue independently of other slots.
local F = require("forma")
local T = require("tests.support.assertions")
local App = require("tests.support.applications.playback")
local Tile = require("tests.support.applications.motion").tile

local function scene()
    local item = F.layer { body = Tile {} }
    local ui, root = T.mount(F.row { item, item, item })
    return F.player(ui), root, root:child(1), root:child(2), root:child(3)
end

local function badge(api)
    local p, root, a, b, c = scene()
    local plan = App.badge(api, a)
    local first = p:play(plan, { owner = root, lane = a })
    local second = p:play(plan, { owner = root, lane = a })
    local other = p:play(App.badge(api, b), { owner = root, lane = b })
    assert(second:explain().blocked == "lane")
    p:advance(0.3)
    local cues = p:drain()
    assert(#cues == 2 and cues[1].run == first and cues[2].run == other)
    assert(math.abs(a:property("scale") - 1.5) < 1e-8)
    assert(other:explain().nodes[1].clock == "motion")
    p:advance(0.2)
    assert(other:status() == "finished" and second:status() == "playing")
    assert(math.abs(a:property("offset_y") - 7.2) < 1e-8)
    p:advance(0.15)
    assert(second:cancel() and not second:cancel() and not second:settle() and #p:drain() == 0)
    local reduced = p:play(App.badge(api, c), { owner = root, reduced = true })
    assert(reduced:status() == "settled" and c:property("scale") == 2 and #p:drain() == 0)
    local settled = p:play(plan, { owner = root })
    p:advance(0.22)
    assert(settled:settle() and settled:status() == "settled" and #p:drain() == 0)
    assert(a:property("offset_y") == 0 and a:property("scale") == 2)
end

local function ordering(api)
    local p, root, a, b, c = scene()
    local Ping = api.tween { property = "offset_x", from = 1, to = 5, duration = 0.25,
        marks = { start = 0, last = 0.25 } }
    assert(Ping:preview(0.5).offset_x == 3 and #p:drain() == 0)
    local plan = F.stagger { interval = 0.25, children = {
        F.parallel { Ping { target = b }, Ping { target = a } }, Ping { target = c },
    } }
    local run = p:play(plan, { owner = root })
    local start = p:drain()
    assert(#start == 2 and start[1].target == b and start[2].target == a)
    p:advance(1)
    local cues = p:drain()
    assert(#cues == 4 and cues[1].target == b and cues[2].target == a)
    assert(cues[3].target == c and cues[3].name == "start" and cues[4].name == "last")
    assert(run:status() == "finished")
end

return function(api)
    badge(api)
    ordering(api)
end
