-- Exercise nested presentation space independently from layout and ensure
-- clip and region queries follow the selected pose after each draw.
local F = require("forma")
local T = require("tests.support.assertions")
local App = require("tests.support.applications.motion")

local function poses(api)
    love.graphics = require("tests.support.graphics.recorder")()
    local ui, outer = T.mount(api.layer {
        offset_x = 7, offset_y = 3, scale = 2,
        body = F.row { padding = 1, F.part("inner", api.layer {
            offset_x = 5, offset_y = 2, scale = 1.5, body = App.tile {},
        }) },
    })
    local child = outer:part("inner")
    local rect = T.draw(ui)[1]
    assert(rect.x == 19 and rect.y == 9 and rect.width == 30 and rect.height == 24)
    local key, owner, hit = ui:hit(48, 32)
    assert(key == "tile" and owner == child:child(1) and hit.width == 30)
    assert(not ui:hit(49, 32) and not ui:hit(9, 5))
    assert(owner:bounds("presented").x == rect.x and owner:bounds("root").x == 1)
    child:set("hit", "layout")
    assert(not ui:hit(48, 32))
    assert(T.draw(ui)[1].x == 19)
    assert(ui:hit(9, 5) == "tile" and not ui:hit(48, 32))
    child:set("hit", "none")
    ui:draw()
    assert(not ui:hit(9, 5) and not ui:hit(19, 9) and #ui:regions() == 0)
    child:set("hit", "presented")
    child:set("scale", 0)
    assert(#T.draw(ui) == 0 and not ui:hit(19, 9))
    T.reject(function() child:set("scale", -1) end, "at least")
    T.reject(function() child:set("hit", "always") end, "hit policy")
    assert(ui:stats().solves == 1 and ui:stats().measures == 3)
end

local function clipped()
    local g = require("tests.support.graphics.text").graphics()
    local Clip = F.layout {
        width = 12, height = 10,
        measure = function(m) return m:measure(1) end,
        arrange = function(a)
            a:clip()
            a:place(1, 0, 0)
        end,
    }
    local ui = T.mount(F.layer { offset_x = 1, scale = 2,
        Clip { F.layer { offset_x = 8, App.tile {} } },
    })
    ui:draw()
    local _, _, box = ui:hit(24, 5)
    assert(box.x == 17 and box.width == 8 and not ui:hit(25, 5))
    local hits = ui:regions()
    assert(#hits == 1 and hits[1].x == 17 and hits[1].width == 8)
    assert(g.clip[1] == 1 and g.clip[3] == 24)
end

local function geometry()
    local ui, row = T.mount(F.row { transitions = { gap = F.transition { duration = 1 } },
        App.tile {}, App.tile {},
    })
    ui:draw()
    row:set("gap", 50)
    ui:advance(0.5)
    assert(row:child(2):bounds().x == 35 and row:bounds().width == 45)
    assert(ui:stats().solves == 2 and ui:stats().sizes == 4)
    local invalid = F.layout {
        properties = { shift = 0 },
        transitions = { shift = F.transition { duration = 1 } },
        measure = function() return 20, 20 end,
        arrange = function(a) assert(a.props.shift ~= 5, "forbidden pose") end,
    }
    local live = ui:mount(invalid {})
    ui:draw()
    live:set("shift", 10)
    T.reject(function() ui:advance(0.5) end, "forbidden pose")
    assert(live:presented("shift") == 0 and live:explain("shift").transition.elapsed == 0)
    ui:advance(1)
    assert(live:presented("shift") == 10 and ui:stats().active == 0)
end

return function()
    poses(F)
    poses(App)
    clipped()
    geometry()
end
