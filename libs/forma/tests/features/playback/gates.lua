-- Exercise the hand gap and the loading cover as different compositions of
-- the same two waits. Only submission of the expected frame can release a gate.
local F = require("forma")
local T = require("tests.support.assertions")
local Tile = require("tests.support.applications.motion").tile

local function cover(api, readyFirst)
    local ui, card = T.mount(F.layer { body = F.bake(Tile {}) })
    local p = F.player(ui)
    local Cover = api.tween { property = "offset_y", from = 12, to = 0, duration = 0.2 }
    local Reveal = api.tween { property = "offset_y", from = 0, to = 12, duration = 0.3 }
    local plan = F.sequence {
        Cover { target = card },
        F.parallel { F.wait("ready"), F.presented(card) },
        Reveal { target = card },
    }
    local run = p:play(plan, { owner = card })
    if readyFirst then assert(run:signal("ready") and not run:signal("ready")) end
    assert(not p:draw())
    p:advance(5)
    assert(card:property("offset_y") == 0)
    local wakes = p:stats().wakeups
    for _ = 1, 120 do p:advance(1 / 120) end
    assert(p:stats().wakeups == wakes)
    local old, latest = p:draw(), p:draw()
    assert(old and latest and not p:acknowledge(old))
    assert(p:acknowledge(latest) and not p:acknowledge(latest))
    if not readyFirst then
        p:advance(10)
        assert(card:property("offset_y") == 0 and run:signal("ready"))
    end
    p:advance(0.15)
    assert(math.abs(card:property("offset_y") - 6) < 1e-8)
    assert(run:cancel() and not run:signal("ready") and p:stats().active == 0)
    local aborted = p:play(plan, { owner = card })
    p:advance(1)
    local receipt = p:draw()
    assert(aborted:cancel() and not p:acknowledge(receipt) and not aborted:signal("ready"))
    local instant = p:play(plan, { owner = card, reduced = true })
    assert(card:property("offset_y") == 0 and p:acknowledge(p:draw()))
    assert(instant:status() == "playing" and instant:signal("ready"))
    assert(instant:status() == "settled" and card:property("offset_y") == 12)
end

local function gap(api)
    local g = love.graphics
    local ui, hand = T.mount(F.row { F.layer { body = F.bake(Tile {}) }, F.bake(Tile {}) })
    local p, card, other = F.player(ui), hand:child(1), hand:child(2)
    p:draw()
    assert(ui:hit(1, 1) == "tile")
    local Hold = api.tween { property = "offset_x", from = 0, to = 10, duration = 0.5 }
    local first = p:play(F.sequence { F.presented(hand), Hold { target = card } },
        { owner = hand, hide = { other } })
    local second = p:play(F.wait("leave"), { owner = card, hide = { other } })
    local count = #g.draws
    local frame = p:draw()
    assert(#g.draws == count + 1 and not ui:hit(11, 1) and ui:hit(1, 1))
    g.setCanvas(g.newCanvas(32, 32, { dpiscale = 1 }))
    assert(not p:draw() and not p:acknowledge(frame))
    g.setCanvas()
    p:advance(12)
    assert(card:property("offset_x") == 0)
    assert(p:acknowledge(p:draw()))
    p:advance(0.25)
    assert(card:property("offset_x") == 5)
    assert(first:cancel())
    p:draw()
    assert(not ui:hit(16, 1))
    assert(second:signal("leave") and second:status() == "finished")
    p:draw()
    assert(ui:hit(16, 1) == "tile" and ui:stats().bakes == 2)
end

local function failure()
    local broken = false
    local Body = F.visual { width = 10, height = 8, draw = function()
        assert(not broken, "test draw failure")
    end }
    local ui, card = T.mount(F.layer { body = Body {} })
    local p = F.player(ui)
    local plan = F.sequence { F.presented(card), F.presented(card) }
    local run = p:play(plan, { owner = card })
    local old = p:draw()
    broken = true
    T.reject(function() p:draw() end, "test draw failure")
    assert(not p:acknowledge(old))
    broken = false
    card:set("scale", 0)
    assert(not p:draw())
    card:set("scale", 1)
    local first = p:draw()
    assert(p:acknowledge(first) and not p:acknowledge(first))
    assert(run:explain().nodes[1].blocked == "presentation")
    assert(p:acknowledge(p:draw()) and run:status() == "finished")
end

local function clipped()
    local g = love.graphics
    g.intersectScissor = function() end
    g.getDimensions = function() return 20, 20 end
    local Clip = F.layout {
        measure = function(m) return m:measure(1) end,
        arrange = function(a)
            a:clip()
            a:place(1, 0, 0)
        end,
    }
    local ui, box = T.mount(Clip { F.layer { body = Tile {} } })
    local p, tile = F.player(ui), box:child(1)
    p:play(F.presented(tile), { owner = box })
    tile:set("offset_x", 10)
    assert(not p:draw())
    tile:set("offset_x", 9)
    g.translate(16, 0)
    assert(not p:draw())
    g.translate(-16, 0)
    assert(p:acknowledge(p:draw()))
end

return function(api)
    cover(api, true)
    cover(api, false)
    gap(api)
    failure()
    clipped()
end
