-- Exercise every milestone expectation against either meter definition using
-- the public API. A graphics recorder makes repeated draw comparisons deterministic.
local F = require("forma")
local app = require("tests.support.applications.meter")
local T = require("tests.support.assertions")
local cases = {}

function cases.sizes(Meter)
    local normal = T.mount(Meter { value = 0.75 })
    local small = T.mount(Meter:extend { width = 80, height = 6 } { value = 0.5 })
    T.meter(normal, 160, 12, 120)
    love.graphics.translate(0, 20)
    T.meter(small, 80, 6, 40, 20)
end

function cases.write(Meter)
    local normal = T.mount(Meter { value = 0.75 })
    local small, live = T.mount(Meter:extend { width = 80, height = 6 } { value = 0.5 })
    live:set("value", 0.25)
    assert(live:part("bar"):property("value") == 0.25)
    T.meter(small, 80, 6, 20)
    T.meter(normal, 160, 12, 120)
    T.meter(small, 80, 6, 20)
end

function cases.reuse(Meter)
    local declaration = Meter { value = 0.5 }
    local first, a = T.mount(declaration)
    local second, b = T.mount(declaration)
    a:set("value", 0)
    assert(b:property("value") == 0.5 and declaration:describe().properties.value.value == 0.5)
    T.meter(first, 160, 12, 0)
    T.meter(second, 160, 12, 80)
    local third = T.mount(declaration)
    T.meter(third, 160, 12, 80)
end

function cases.promotion(Meter)
    local original = Meter { value = 0.75 }
    local _, live = T.mount(original)
    live:set("value", 0)
    local Narrow = original:extend { width = 80 }
    local promoted = T.mount(Narrow {})
    local explicit = T.mount(Narrow { value = 0.5 })
    T.meter(promoted, 80, 12, 60)
    T.meter(explicit, 80, 12, 40)
end

function cases.patch(Meter)
    local Short = Meter:extend { parts = { bar = { height = 4 } } }
    local ui, live = T.mount(Short {})
    live:set("value", 0.5)
    T.meter(ui, 160, 4, 80)
    local normal = T.mount(Meter {})
    T.meter(normal, 160, 12, 160)
end

function cases.replacement(Meter)
    local Compact = Meter:extend { width = 80, height = 6 }
    local Segmented = Compact:extend { parts = { bar = F.replace(app.ticks) } }
    local ui, live = T.mount(Segmented { value = 0.5 })
    local ticks = T.draw(ui)
    assert(#ticks == 4 and ticks[4].x == 30 and ticks[4].width == 9 and ticks[4].height == 6)
    live:set("value", 0.25)
    assert(#T.draw(ui) == 2)
    T.reject(function()
        Compact:extend { parts = { bar = F.replace(F.visual { draw = function() end }) } }
    end, "parts.bar.value", "missing")
end

function cases.failure(Meter)
    local ui, live = T.mount(Meter { value = 0.5 })
    T.reject(function() live:set("value", 1.5) end, "root.value", "1.5")
    T.reject(function() live:set("vlaue", 0) end, "root.vlaue")
    T.reject(function() live:part("bar"):set("value", 0) end, "root.parts.bar.value", "bound", "root.value")
    T.reject(function() Meter { value = 1.5 } end, "component.value")
    T.reject(function() Meter { vlaue = 1 } end, "component.vlaue")
    T.meter(ui, 160, 12, 80)
end

function cases.inspection(Meter)
    local description = Meter:describe()
    local field = description.properties.value
    assert(field.min == 0 and field.max == 1 and field.default == 1)
    assert(description.parts.bar.properties.value.binding == "value")
    local ui, live = T.mount(Meter {})
    live:set("value", 0.25)
    local info = live:part("bar"):explain("value")
    assert(info.source == "binding" and info.value == 0.25)
    assert(info.parent.path == "root.value" and info.parent.source == "instance")
    assert(info.parent.value == 0.25 and #love.graphics.calls == 0)
    info.parent.value, field.max = 0, 0
    assert(Meter:describe().properties.value.max == 1)
    T.meter(ui, 160, 12, 40)
end

function cases.isolation(Meter)
    local g = love.graphics
    local callback = love.draw
    g.setColor(1, 0, 0.5)
    g.translate(7, 9)
    local ui = T.mount(Meter {})
    local throwing = F.visual {
        properties = { value = 1 },
        draw = function()
            g.setColor(0, 1, 0)
            g.translate(5, 10)
            error("expected draw failure")
        end,
    }
    local bad = T.mount(Meter { parts = { bar = F.replace(throwing) } })
    assert(love.draw == callback)
    local function check()
        local r, green, blue = g.getColor()
        local x, y = g.transformPoint(0, 0)
        assert(r == 1 and green == 0 and blue == 0.5)
        assert(x == 7 and y == 9 and g.getStackDepth() == 0)
    end
    ui:draw()
    check()
    T.reject(function() bad:draw() end, "expected draw failure")
    check()
end

return cases
