-- Count preparation in two existing Quali layouts as inputs change. Run from
-- the repository root with LuaJIT, outside the Forma runtime and test suite.
package.path = "quali/?.lua;" .. package.path
local Hand = require("ui.love.hand.layout")
local Window = require("ui.love.cards.collections.virtual_window_retention")
local Stats = require("ui.love.render.instrumentation")

local function hands()
    local builds, hits = 0, 0
    local function noop() end
    local sink = {
        begin_frame = noop, finish_frame = noop, begin_scope = noop, finish_scope = noop,
        layout = function(label, reused)
            if label ~= "Hand fan" then return end
            if reused then hits = hits + 1 else builds = builds + 1 end
        end,
    }
    assert(Stats.set_sink(sink))
    local options = { layout_cache = {}, curve = 2, fan_angle = 0.1 }
    local rect = { x = 0, y = 0, w = 560, h = 170 }
    local function sample(label, dx)
        builds, hits = 0, 0
        for frame = 1, 120 do
            rect.x = frame * dx
            local a = Hand.retained(5, rect, options)
            local b = Hand.retained(5, rect, options)
            assert(a == b)
        end
        print(label, "builds", builds, "hits", hits)
    end
    sample("stationary", 0)
    sample("translated", 1)
    Stats.clear_sink(sink)
end

local function rows(count)
    local state, visits = {}, 0
    local options = {
        viewport = { x = 5, y = 10, w = 220, h = 100 },
        scroll = 0, column_width = 95, row_height = 30, total_count = count, offsets = {},
        item_at = function(index) return index end,
        measure_item = function(index)
            visits = visits + 1
            return { height = index == 1 and 40 or 30 }
        end,
    }
    local function sample(label)
        visits = 0
        local result = Window.layout(state, options)
        print(count, label, "measurement requests", visits, "first", result.first_index, "last", result.last_index)
    end
    sample("cold")
    sample("settle")
    sample("stable")
    options.scroll = 2
    sample("scroll 2")
    options.scroll = 160
    sample("scroll 160")
end

hands()
rows(300)
rows(30000)
