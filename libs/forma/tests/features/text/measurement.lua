-- Author a label independently, then compare a wrapped caption and a
-- neighboring meter through changes that affect paint, metrics or position.
local F = require("forma")
local T = require("tests.support.assertions")
local S = require("tests.support.graphics.text")

local function independent()
    local g, font = S.graphics(), S.font(10)
    local Label = F.visual {
        properties = { font = F.font, text = "" },
        measure = function(m)
            local face = m.props.font
            return face:getWidth(m.props.text), face:getHeight(), { step = 5 }
        end,
        draw = function(c, _, plan)
            assert(c.width == 15 and c.height == 10 and plan.step == 5)
            love.graphics.setFont(c.font)
            love.graphics.print(c.text, 0, 0)
        end,
    }
    for _, label in ipairs({ Label, F.text }) do
        local ui, v = T.mount(F.row { label { font = font, text = "one" }, F.meter {} })
        assert(v:child(2):bounds().x == 15)
        local calls = font.calls
        for _ = 1, 120 do ui:draw() end
        assert(font.calls == calls and ui:stats().measures == 2)
    end
    assert(g.count == 240)
    T.reject(function() F.text { font = "bad" } end, "font")
    T.reject(function() F.text { text = {} } end, "content")
end

local function edits()
    local g, font, annotations = S.graphics(), S.font(10), 0
    local function mark(text, marks)
        annotations = annotations + 1
        marks:apply(1, 3, F.span, { hover = "word" })
    end
    local Label = F.text:extend { annotate = mark, line_gap = 2, font = font }
    local ui, root = T.mount(F.column { width = 40, gap = 1,
        F.part("caption", Label { text = "one two" }), F.part("bar", F.meter {}) })
    local label, bar = root:part("caption"), root:part("bar")
    ui:draw()
    local calls = font.calls
    assert(bar:bounds().y == 11 and annotations == 1)
    label:set("color", { 0, 1, 0 })
    ui:draw()
    assert(font.calls == calls and ui:stats().solves == 1 and g.printed[2].color[1] == 0)
    root:set("width", 20)
    assert(bar:bounds().y == 23 and font.calls == calls and annotations == 1)
    assert(label:bounds().height == 22 and #label:measurement().lines == 2)
    local detached = label:measurement()
    detached.lines[1].text = "changed"
    assert(label:measurement().lines[1].text == "one")
    label:set("text", "one")
    assert(bar:bounds().y == 11 and annotations == 2)
    label:set("font_revision", 1)
    local before = font.calls
    ui:draw()
    assert(font.calls > before and annotations == 2)
    label:set("vocabulary_revision", 1)
    ui:draw()
    assert(annotations == 3)
end

local function fitting()
    local big, small = S.font(16, 8), S.font(10, 5)
    local fonts = { big, small }
    local fit = F.fit { fonts = fonts }
    local _, title = T.mount(F.text { text = "Title", width = 30, height = 10, fit = fit })
    assert(title:measurement().candidate == 2 and not title:measurement().overflow)
    title:set("width", 20)
    assert(title:measurement().overflow and title:explain_bounds().overflow)
    local Group = F.fit_group { fonts = fonts, gap = 2 }
    local ui, stack = T.mount(Group { width = 50, height = 22,
        F.text { text = "First" }, F.text { text = "Other" } })
    assert(stack:measurement().candidate == 2 and stack:child(2):bounds().y == 12)
    local probes = ui:stats().probes
    assert(probes > 0 and stack:child(1):bounds().height == 10)
    stack:bounds()
    assert(ui:stats().probes == probes)
    stack:set("height", 34)
    assert(stack:measurement().candidate == 1 and stack:child(2):bounds().y == 18)
    stack:set("height", 1)
    assert(stack:measurement().overflow)
end

return function()
    independent()
    edits()
    fitting()
end
