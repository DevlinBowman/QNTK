-- Compare pointer routing over the same menu with a transparent hint,
-- a floating action and a panel that absorbs the rest of its rectangle.
local F = require("forma")
local List = require("engineering.audit.menus.list")

local Stack = F.layout {
    measure = function(m)
        local w, h = m:measure(1)
        m:measure(2)
        return w, h
    end,
    arrange = function(a)
        a:place(1, 0, 0)
        a:place(2, 0, 0)
    end,
}

local Popup = F.visual {
    properties = { panel = false },
    draw = function(c, region)
        if c.panel then region("panel", 0, 0, c.width, c.height, "action") end
        region("dismiss", 0, 0, c.width / 2, c.height, "action")
    end,
}

return function(items, keyOf, layout)
    local ui = F.new()
    local w, h = layout.list.w / 2, layout.button_height
    local Menu = List(items, keyOf, layout.list.w, layout.button_gap)
    local root = ui:mount(Stack {
        Menu { row_height = h },
        F.layer { hit = "none", body = F.bake(Popup { width = w, height = h }) },
    })
    local overlay, source = root:child(2), keyOf(items[1])
    ui:draw()
    assert(ui:hit(1, 1, "action") == source)
    local base = ui:stats()
    overlay:set("hit", "presented")
    ui:draw()
    assert(ui:hit(1, 1, "action") == "dismiss" and ui:hit(w - 1, 1, "action") == source)
    assert(ui:stats().bakes == base.bakes)
    overlay:child(1):set("panel", true)
    ui:draw()
    assert(ui:hit(1, 1, "action") == "dismiss" and ui:hit(w - 1, 1, "action") == "panel")
    assert(ui:hit(w + 1, 1, "action") == source)
    assert(ui:stats().bakes == base.bakes + 1 and ui:stats().solves == base.solves)
    ui:release_bakes()
    print("Popup action geometry passed through, claimed controls only, then absorbed the panel interior.")
end
