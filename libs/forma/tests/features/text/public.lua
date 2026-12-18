-- Verify the standard factory with access only to public constructors.
-- The second consumer composes its own measured title and embedded marker.
local F = require("forma")
local S = require("tests.support.graphics.text")
local T = require("tests.support.assertions")

local function isolated()
    local api = { layout = F.layout, record = F.record, property = F.property, number = F.number }
    require("forma.standard.text.init")(api)
    local font = S.font(10)
    local Word = api.span:extend { hover = "subject" }
    local Icon = F.visual { width = 4, height = 4, draw = function() end }
    local line = api.rich { Word { text = "Gem" }, api.inline { body = Icon {} } }
    local ui, root = T.mount(api.fit_group { fonts = { font } } {
        api.text { text = line }, api.text { text = "second" },
    })
    ui:draw()
    assert(root:child(1):child(1):bounds().x == 15)
    assert(ui:hit(1, 1) == "subject")
    assert(root:child(2):bounds().y == 10)
end

local function marker()
    local publish, read = F.record("plot")
    local Plot = F.layout {
        properties = { caption = "", font = F.font },
        measure = function(m)
            local f, title = m.props.font, m.props.caption
            local w, h = f:getWidth(title), f:getHeight()
            local dot, height = m:measure(1)
            local plan = publish({ title = title, x = w }, { marker = w })
            return w + dot, math.max(h, height), plan
        end,
        arrange = function(a, plan)
            a:place(1, read(plan).x, 0)
        end,
        draw = function(c, region, plan)
            love.graphics.setFont(c.font)
            love.graphics.print(read(plan).title, 0, 0)
            region("axis", 0, 0, read(plan).x, c.height)
        end,
    }
    local ui, root = T.mount(Plot { font = S.font(10), caption = "Time", F.meter { width = 10 } })
    ui:draw()
    assert(ui:hit(19, 1) == "axis" and not ui:hit(20, 1))
    root:set("caption", "Duration")
    assert(root:measurement().marker == 40 and root:child(1):bounds().x == 40)
end

return function()
    S.graphics()
    isolated()
    marker()
end
