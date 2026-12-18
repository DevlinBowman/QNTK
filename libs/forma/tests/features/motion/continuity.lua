-- Hold identity fixed across reordering, then reuse a key while its old
-- run and capture would otherwise still be in flight.
local F = require("forma")
local T = require("tests.support.assertions")
local App = require("tests.support.applications.motion")

local function continuity(api)
    local g = require("tests.support.graphics.canvas")()
    love.graphics = g
    local Move = api.layer:extend { transitions = { offset_x = api.transition { duration = 1 } } }
    local item = Move { body = F.part("tile", App.tile {}) }
    local ui, row = T.mount(F.bake(F.row { F.key("A", item), F.key("B", item), F.key("C", item) }))
    local b = row:item("B")
    local tile = b:part("tile")
    tile:set("selected", true)
    ui:focus(tile)
    local capture = ui:capture("mouse", tile)
    ui:draw()
    b:set("offset_x", 100)
    assert(ui:advance(0.5) == 1)
    assert(row:reconcile { "C", "A", "B" } and not row:reconcile { "C", "A", "B" })
    ui:draw()
    assert(row:child(3) == b and ui:focused() == tile and capture:status() == "held")
    assert(b:property("offset_x") == 100 and b:presented("offset_x") == 50)
    assert(tile:property("selected") and not row:item("C"):part("tile"):property("selected"))
    assert(tile:bounds("root").x == 20 and tile:bounds("presented").x == 70)
    assert(g.draws[6].x == 70 and ui:hit(71, 1) == "tile" and not ui:hit(21, 1))
    assert(ui:stats().bakes == 3 and g.created == 3)
    row:reconcile { "C", "A" }
    assert(not b:alive() and not tile:alive() and not ui:focused() and not row:item("B"))
    assert(ui:stats().active == 0 and ui:stats().cancels == 1 and g.released == 1)
    local status, reason = capture:status()
    assert(status == "cancelled" and reason == "retired")
    row:reconcile { "C", "A", F.key("B", item) }
    local fresh = row:item("B")
    local claim = ui:capture("mouse", fresh)
    assert(not capture:release() and claim:status() == "held")
    assert(not fresh:part("tile"):property("selected") and fresh:presented("offset_x") == 0)
    assert(ui:advance(10) == 0 and fresh:alive() and claim:release() and not claim:release())
    T.reject(function() b:set("offset_x", 1) end, "retired")
    ui:draw()
    assert(ui:hit(21, 1) == "tile" and g.created == 4)
end

local function rejected()
    love.graphics = require("tests.support.graphics.canvas")()
    local ui, row = T.mount(F.row { keyed = true })
    local seen
    local bad = F.layout {
        measure = function() return 10, 8 end,
        arrange = function()
            seen = row:child(1)
            error("failed trial")
        end,
    }
    local item = F.bake(App.tile {})
    row:reconcile { F.key("A", item) }
    ui:draw()
    local a = row:item("A")
    ui:focus(a)
    local capture = ui:capture("pointer", a)
    T.reject(function() row:reconcile { "A", "A" } end, "duplicate key A")
    T.reject(function() row:reconcile { F.key("A", bad {}) } end, "changed declaration")
    T.reject(function() row:reconcile { F.key("X", bad {}) } end, "failed trial")
    assert(seen == a, "a trial exposed a new visit before publication")
    T.reject(function() row:reconcile { "missing" } end, "unknown key")
    T.reject(function() ui:capture("pointer", a) end, "already captured")
    assert(ui:focused() == a and a:alive() and row:child(1) == a and ui:hit(1, 1) == "tile")
    assert(ui:stats().canvases == 1 and ui:stats().visits == 2)
    local other, foreign = T.mount(App.tile {})
    T.reject(function() ui:focus(foreign) end, "foreign")
    T.reject(function() other:capture("pointer", a) end, "foreign")
    ui:mount(App.tile {})
    assert(not row:alive() and capture:status() == "cancelled" and not ui:focused())
    assert(love.graphics.released == 1)
end

local function binding()
    local Entry = F.component {
        properties = { selected = false },
        body = F.part("cards", F.column { keyed = true }),
    }
    local ui, root = T.mount(Entry {})
    local cards = root:part("cards")
    local tile = F.key("item", F.bake(App.tile { selected = F.props.selected }))
    for _ = 1, 8 do
        cards:reconcile { tile, F.key("second", App.tile { selected = F.props.selected }) }
        cards:reconcile { "item" }
        root:set("selected", true)
        ui:draw()
        assert(cards:item("item"):property("selected"))
        cards:reconcile {}
        root:set("selected", false)
        ui:draw()
    end
    assert(ui:stats().canvases == 0 and cards:bounds().width == 0)
end

return function()
    continuity(F)
    continuity(App)
    rejected()
    binding()
end
