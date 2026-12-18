-- Distinguish semantic identity from physical fragments, and prove that
-- embedded components retain their own state, projection and lifetime.
local F = require("forma")
local S = require("tests.support.graphics.text")
local T = require("tests.support.assertions")

local function regions()
    local g, font = S.graphics(), S.font(10)
    local Keyword = F.span:extend { color = { 0, 1, 0 }, hover = "phase" }
    local term = Keyword { text = "Main Phase" }
    local text = F.rich { "a ", term, " ", term }
    local ui, v = T.mount(F.bake(F.text { text = text, width = 30, font = font,
        action = "activation", hover = "body" }))
    ui:draw()
    assert(g.count == 4 and g.printed[1].text == "a Main" and g.printed[2].text == "Phase")
    assert(type(g.printed[1].raw) == "table" and g.printed[1].raw[3][2] == 1)
    local key, owner, first = ui:hit(12, 5)
    local _, _, second = ui:hit(2, 15)
    local _, _, other = ui:hit(2, 25)
    assert(key == "phase" and owner == v and first.x == 10 and first.width == 20)
    assert(first.occurrence == second.occurrence and second.occurrence ~= other.occurrence)
    assert(ui:hit(27, 15) == "body" and ui:hit(15, 5, "action") == "activation")
    local hints = { phase = "before" }
    local calls = font.calls
    for i = 1, 120 do
        hints.phase = i
        g.translate(1, 0)
        ui:draw()
        assert(hints[ui:hit(12, 5)] == i)
    end
    assert(ui:stats().bakes == 1 and ui:stats().paints == 1 and font.calls == calls)
    assert(g.draws[121].x == 120)
    v:set("width", 80)
    ui:draw()
    assert(ui:hit(44, 5) == "phase" and font.calls == calls)
end

local function inline()
    local g, font = S.graphics(), S.font(10)
    local icon = F.live(F.visual { width = 5, height = 5, properties = { frame = 0 },
        draw = function(c, region)
            love.graphics.rectangle("fill", 0, 0, c.width, c.height)
            region("symbol", 0, 0, 5, 5)
        end,
    })
    local Symbol = F.inline:extend { body = icon {}, width = F.em(1), height = F.em(1), align = "middle" }
    local group = F.span { wrap = "none", text = F.rich { "2 ", Symbol {} } }
    local ui, v = T.mount(F.bake(F.text { text = F.rich { "Pay ", group }, font = font, width = 30 }))
    local child = v:child(1)
    for i = 1, 120 do
        child:set("frame", i)
        ui:draw()
    end
    local rect = child:bounds("root")
    assert(rect.x == 10 and rect.y == 10 and rect.width == 10 and rect.height == 10)
    local key, owner, hit = ui:hit(19, 19)
    assert(key == "symbol" and owner == child and hit.width == 10 and hit.x == 10)
    assert(g.count == 2 and g.printed[2].text == "2 " and #g.calls == 120)
    assert(g.calls[120].x == 10 and g.calls[120].width == 10)
    assert(ui:stats().solves == 1 and ui:stats().bakes == 1 and ui:stats().reuses == 119)
    local old = v:property("text")
    v:set("text", "replacement")
    T.reject(function() v:bounds() end, "root measure", "new mount")
    assert(v:property("text") == old and v:child(1) == child)
end

local function typography()
    local g, font = S.graphics(), S.font(10)
    local Big = F.span:extend { font = S.font(16), underline = true }
    local content = F.rich { "A", F.span { color = { 1, 0, 0 }, text = "V" }, Big { text = "X" } }
    local ui, label = T.mount(F.text { font = font, text = content })
    ui:draw()
    assert(label:bounds().width == 17 and label:bounds().height == 16)
    assert(g.printed[1].y == 6 and g.printed[2].x == 9 and g.printed[2].y == 0)
    assert(#g.calls == 1 and g.calls[1].y == 14)
    local _, title = T.mount(F.text { text = "Caféé", width = 20, font = font,
        wrap = "none", overflow = "ellipsis" })
    assert(title:measurement().lines[1].text == "Caf…")
    local _, copy = T.mount(F.text { text = "Extraordinary\n\nComplete words.", width = 42, font = font })
    local lines = copy:measurement().lines
    assert(#lines == 4 and lines[1].text == "Extraordinary" and lines[2].text == "")
    assert(lines[3].text == "Complete" and lines[4].text == "words." and copy:measurement().overflow)
end

local function reject()
    local Label = F.text:extend { font = S.font(12) }
    local function check(text, annotate)
        local _, v = T.mount(Label { text = text, annotate = annotate })
        v:bounds()
    end
    T.reject(function()
        check("é", function(_, marks) marks:apply(1, 1, F.span) end)
    end, "UTF-8")
    T.reject(function()
        check("abc", function(_, marks)
            marks:apply(1, 2, F.span)
            marks:apply(2, 3, F.span)
        end)
    end, "overlapping")
end

return function()
    regions()
    inline()
    typography()
    reject()
end
