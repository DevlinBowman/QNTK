-- Compare the library timing and an independent application definition.
-- Check interrupted, equal, immediate, bound and rejected destinations.
local F = require("forma")
local T = require("tests.support.assertions")
local App = require("tests.support.applications.motion")

local function retarget(api)
    love.graphics = require("tests.support.graphics.recorder")()
    local timing = api.transition { duration = 1 }
    local Tile = api.layer:extend { transitions = { offset_x = timing } }
    local ui, card = T.mount(Tile { body = App.tile {} })
    ui:draw()
    card:set("offset_x", 100)
    assert(card:property("offset_x") == 100 and card:presented("offset_x") == 0)
    assert(ui:advance(0.5) == 1 and T.draw(ui)[1].x == 50)
    card:set("offset_x", 100)
    assert(ui:stats().starts == 1)
    card:set("offset_x", 20)
    local report = card:explain("offset_x")
    assert(report.transition.from == 50 and report.transition.to == 20 and report.transition.elapsed == 0)
    report.transition.from = 0
    assert(T.draw(ui)[1].x == 50 and ui:advance(0) == 0)
    ui:advance(0.5)
    assert(T.draw(ui)[1].x == 35)
    T.reject(function() card:set("offset_x", math.huge) end, "finite")
    ui:advance(1.2)
    assert(T.draw(ui)[1].x == 20 and ui:advance(2) == 0)
    assert(ui:stats().finishes == 1 and ui:stats().cancels == 1)
    card:set("offset_x", 60)
    ui:advance(0.25)
    assert(card:cancel("offset_x") and card:property("offset_x") == 30)
    assert(not card:cancel("offset_x") and ui:advance(2) == 0)
    card:set("offset_x", 5)
    assert(card:settle("offset_x") and card:presented("offset_x") == 5)
    local Instant = Tile:extend { transitions = { offset_x = timing:extend { duration = 0 } } }
    local quick = ui:mount(Instant { body = App.tile {} })
    quick:set("offset_x", 70)
    assert(quick:presented("offset_x") == 70 and ui:stats().starts == 0)
end

local function meter(api)
    local timing = api.transition { duration = 2, ease = function(t) return t * t end }
    local Meter = F.meter:extend { transitions = { value = timing } }
    local ui, bar = T.mount(Meter { value = 0 })
    bar:set("value", 1)
    ui:advance(1)
    T.meter(ui, 160, 12, 40, 0)
    assert(bar:part("bar"):presented("value") == 0.25)
    assert(bar:part("bar"):explain("value").parent.value == 1)
    T.reject(function() bar:part("bar"):cancel("value") end, "binding source")
    T.reject(function() bar:set("value", 2) end, "at most")
    ui:advance(1)
    T.meter(ui, 160, 12, 160, 0)
    assert(ui:stats().solves == 1)
end

local function atomic()
    local bad = true
    local step = F.timing { duration = 1, sample = function(_, to, t)
        if bad then return -1 end
        return to * t
    end }
    local ui, card = T.mount(F.layer { body = App.tile {}, transitions = {
        offset_y = F.transition { duration = 1 }, scale = step,
    } })
    card:set("offset_y", 10)
    card:set("scale", 4)
    T.reject(function() ui:advance(0.5) end, "scale", "at least")
    assert(card:presented("offset_y") == 0 and card:explain("scale").transition.elapsed == 0)
    bad = false
    ui:advance(0.5)
    assert(card:presented("offset_y") == 5 and card:presented("scale") == 2)
    T.reject(function() ui:advance(-1) end, "delta")
    T.reject(function() F.transition { duration = 0/0 } end, "duration")
    T.reject(function() App.tile { transitions = { selected = step } } end, "numeric")
    T.reject(function() F.meter { parts = { bar = { transitions = { value = step } } } } end, "binding source")
end

local function scalable()
    local ui, row = T.mount(F.row { App.tile {}, transitions = { width = F.transition { duration = 1 } } })
    row:set("width", 80)
    assert(row:presented("width") == 10)
    ui:advance(0.5)
    assert(row:bounds().width == 45)
    local cancelled = row:cancel("width")
    assert(cancelled and ui:advance(1) == 0 and row:bounds().width == 45)
end

local function reentrant()
    local ui, row
    local step = F.timing { duration = 1, sample = function()
        row:set("gap", 3)
    end }
    ui, row = T.mount(F.row { transitions = { gap = step } })
    row:set("gap", 5)
    T.reject(function() ui:advance(0.25) end, "cannot write")
    assert(row:cancel("gap") and row:presented("gap") == 0)
end

return function()
    scalable()
    reentrant()
    for _, api in ipairs { F, App } do
        retarget(api)
        meter(api)
    end
    atomic()
end
