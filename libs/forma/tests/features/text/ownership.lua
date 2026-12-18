-- Challenge public resource contracts and lifetime boundaries. Inspecting
-- an occurrence or rejecting an edit must never change another use.
local F = require("forma")
local T = require("tests.support.assertions")
local S = require("tests.support.graphics.text")

local function specialization()
    local font, g = S.font(12), S.graphics()
    local green = { 0, 1, 0 }
    local Label = F.component {
        properties = { contents = F.content, ink = F.color, face = F.font },
        face = font, ink = green,
        body = F.part("copy", F.text {
            text = F.props.contents, font = F.props.face, color = F.props.ink,
        }),
    }
    local words = F.rich { F.span { text = "Copy", hover = "subject" } }
    local declaration = Label { contents = words }
    local Small = declaration:extend { face = S.font(8), parts = { copy = { align = "right" } } }
    green[2] = 0
    local ui, first = T.mount(declaration)
    local _, other = T.mount(Small {})
    ui:draw()
    local copy = first:part("copy")
    assert(g.printed[1].color[2] == 1 and copy:property("font") == font)
    assert(copy:explain("text").parent.path == "root.contents")
    assert(first:bounds().height == 12 and other:bounds().height == 8)
    local plan = copy:measurement()
    plan.fragments.hover[1].key = "changed"
    assert(ui:hit(1, 1) == "subject" and other:part("copy"):measurement().fragments.hover[1].key == "subject")
    T.reject(function() first:property("ink")[1] = 1 end, "read-only")
    T.reject(function() first:set("face", {}) end, "root.face")
    T.reject(function() first:set("ink", { 1, 2 }) end, "root.ink")
    T.reject(function() copy:set("text", "wrong") end, "bound")
    T.reject(function() Label { parts = { copy = F.replace(F.row) } } end, "missing")
end

local function group()
    local Group = F.fit_group { fonts = { S.font(12), S.font(8) } }
    local Caption = F.component {
        properties = { value = "long" },
        body = F.text { text = F.props.value },
    }
    local _, root = T.mount(Group { width = 20, Caption {} })
    assert(root:measurement().candidate == 2)
    root:child(1):set("value", "yes")
    assert(root:measurement().candidate == 1)
    local _, bad = T.mount(Group { F.row {} })
    T.reject(function() bad:bounds() end, "unsupported variant")
end

local function embedded()
    local g = S.graphics()
    local Icon = F.visual { width = 20, height = 12, draw = function(_, region)
        region("whole", 0, 0, 20, 12)
    end }
    local body = F.inline { body = Icon {} }
    local content = F.rich { body }
    local description = content:describe()
    description.items[1] = "gone"
    assert(content:describe().items[1] == body)
    local ui = T.mount(F.text { text = content, font = S.font(10), padding = 2,
        width = 14, height = 14, overflow = "clip" })
    ui:draw()
    assert(g.clip[1] == 2 and g.clip[3] == 10)
    local key, _, b = ui:hit(5, 5)
    assert(key == "whole" and b.x == 2 and b.width == 10)
    assert(not ui:hit(12, 5) and not ui:hit(5, 12))
    local word = F.span { text = "Word", color = { 1, 0, 0 } }
    local copy = word:extend { hover = "keyword" }
    assert(copy:describe().text == "Word" and not word:describe().hover)
end

local function rollback()
    local font = S.font(10)
    local ui, v = T.mount(F.text { text = "ok", font = font })
    ui:draw()
    local function broken() error("no vocabulary") end
    v:set("annotate", broken)
    v:set("text", "changed")
    T.reject(function() v:bounds() end, "root measure", "no vocabulary")
    assert(v:property("text") == "ok" and v:property("annotate") == false)
    assert(v:measurement().lines[1].text == "ok" and ui:stats().failures == 1)
    v:set("text", "again")
    ui:draw()
    assert(v:measurement().lines[1].text == "again")
end

return function()
    specialization()
    group()
    rollback()
    embedded()
end
