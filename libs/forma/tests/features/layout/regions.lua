-- Reproduce printed text with two hover spans and an overlapping action.
-- The application resolves current eligibility independently on every query.
local F = require("forma")
local T = require("tests.support.assertions")
local D = require("tests.support.layouts")
local draws, saved
local Text = F.visual {
    width = 80, height = 20, properties = { label = "rush" },
    draw = function(c, region)
        draws = draws + 1
        saved = region
        region("ability", 2, 2, 75, 15, "action")
        region(c.label, 4, 2, 24, 8)
        region("draw", 36, 2, 20, 8)
        region("draw", 0, 11, 12, 8)
        region("edge", 76, 18, 15, 8)
    end,
}
local Face = F.component {
    body = F.column { padding = 2, F.part("text", Text {}) },
}

local function exercise(Card)
    draws = 0
    local ui, row = T.mount(F.row { gap = 8, Card {}, Card {} })
    local left, right = row:child(1):part("text"), row:child(2):part("text")
    assert(not ui:hit(6, 4) and not ui:regions())
    ui:draw()
    local items = ui:regions("action")
    assert(#items == 2 and items[1].owner == right and items[2].owner == left)
    assert(items[1].x == 96 and items[1].key == "ability" and #ui:regions() == 8)
    items[1].x = -1
    assert(ui:regions("action")[1].x == 96)
    T.reject(function() saved("invalid", 1, 1, 1, 1) end, "current visual")
    local key, owner, box = ui:hit(98, 4)
    assert(key == "rush" and owner == right and box.x == 98 and box.y == 4)
    box.x = 0
    assert(not ui:hit(30, 4) and ui:hit(38, 4) == "draw" and ui:hit(3, 15) == "draw")
    assert(ui:hit(81, 20) == "edge" and not ui:hit(82, 20))
    local actions = { [left] = { ability = "old" } }
    local function current()
        local id, target = ui:hit(6, 4, "action")
        return actions[target][id]
    end
    assert(current() == "old")
    actions[left].ability = "new"
    assert(current() == "new")
    actions[left].ability = nil
    assert(not current() and ui:hit(6, 4) == "rush")
    assert(draws == 2 and ui:stats().solves == 1)
    row:set("gap", 40)
    assert(not ui:hit(98, 4))
    ui:draw()
    assert(not ui:hit(98, 4) and ui:hit(130, 4) == "rush")
    right:set("label", "guard")
    ui:draw()
    assert(ui:hit(130, 4) == "guard" and ui:hit(6, 4) == "rush")
    assert(draws == (Card == Face and 6 or 3))
    ui:mount(Card {})
    assert(not ui:hit(6, 4))
end

return function()
    love.graphics = require("tests.support.graphics.canvas")()
    exercise(Face)
    exercise(F.bake(Face))
    local face = F.bake(Face {})
    local ui, strip = T.mount(D.Spread { width = 84, face, face })
    ui:draw()
    local _, top = ui:hit(6, 4)
    assert(top == strip:child(2):part("text"))
    local hits = ui:regions("action")
    assert(#hits == 2 and hits[1].owner == top)
    ui:unmount()
    assert(not hits[1].owner:alive() and not ui:regions())
end
