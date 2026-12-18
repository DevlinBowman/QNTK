-- Count application callbacks across 120 settled widgets. Repeated host
-- draws and stationary pointer queries must reuse every prepared result.
local F = require("forma")
local T = require("tests.support.assertions")
local D = require("tests.support.layouts")

local function build(count)
    local Text = F.visual {
        width = 80, height = 12, properties = { word = "rush", unused = 0 },
        draw = function(c, region)
            count.draw = count.draw + 1
            region(c.word, 2, 2, 30, 8)
        end,
    }
    local Card = F.bake(D.row(count) { F.part("line", Text {}) })
    local Wrapper = F.component { body = Card }
    local items = {}
    for i = 1, 120 do items[i] = Wrapper {} end
    return F.column { children = items }
end

return function()
    local count = { draw = 0, measure = 0, arrange = 0 }
    love.graphics = require("tests.support.graphics.canvas")()
    local ui, list = T.mount(build(count))
    local line = list:child(1):part("line")
    ui:draw()
    assert(ui:hit(3, 3) == "rush")
    assert(not ui:hit(3, 3, "action"))
    for frame = 1, 120 do
        for i = 1, 120 do list:child(i):part("line"):set("word", "rush") end
        line:set("unused", frame)
        ui:draw()
        assert(ui:hit(3, 3) == "rush" and not ui:hit(3, 3, "action"))
    end
    local warm = ui:stats()
    assert(count.draw == 120 and count.measure == 120 and count.arrange == 120)
    assert(warm.visits == 361 and warm.solves == 1 and warm.picks == 2)
    assert(warm.bakes == 120 and warm.reuses == 14400 and warm.canvases == 120)
    line:set("word", "guard")
    ui:draw()
    assert(ui:hit(3, 3) == "guard" and ui:stats().picks == 3)
    assert(count.draw == 121 and count.measure == 120 and count.arrange == 120)
    assert(ui:stats().bakes == 121 and ui:stats().reuses == 14519)
end
