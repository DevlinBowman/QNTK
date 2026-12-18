-- Layer a live animation between two retained portions of a screen.
-- Native composition still runs each frame in the authored stacking order.
local F = require("forma")
local T = require("tests.support.assertions")
local D = require("tests.support.layouts")

return function()
    local g = require("tests.support.graphics.canvas")()
    love.graphics = g
    local counts = { still = 0, loop = 0 }
    local Still = F.visual {
        width = 80, height = 20,
        draw = function(_, region)
            counts.still = counts.still + 1
            region("caption", 2, 2, 50, 12)
        end,
    }
    local Loop = F.live(F.visual {
        width = 80, height = 20, properties = { frame = 0 },
        draw = function(c)
            assert(#g.draws == counts.loop * 2 + 1 and c.frame == counts.loop % 4)
            counts.loop = counts.loop + 1
        end,
    })
    local Card = F.component { body = D.Spread {
        width = 80, Still {}, F.part("art", Loop {}), F.part("text", Still {}),
    } }
    local ui, screen = T.mount(F.bake(F.column { Card {} }))
    local art, text = screen:child(1):part("art"), screen:child(1):part("text")
    for frame = 0, 119 do
        art:set("frame", frame % 4)
        ui:draw()
        local key, owner = ui:hit(4, 4)
        assert(key == "caption" and owner == text)
    end
    local work = ui:stats()
    assert(counts.loop == 120 and counts.still == 2 and #g.draws == 240)
    assert(work.bakes == 2 and work.reuses == 238 and work.picks == 1 and work.solves == 1)
end
