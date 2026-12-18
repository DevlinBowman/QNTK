-- Check order, public scope and specialization against independent applications
-- of the same layout, including invalid structures and replacement layouts.
local F = require("forma")
local T = require("tests.support.assertions")
local D = require("tests.support.layouts")

local function structure()
    local x = F.part("first", D.Small {})
    local y = F.part("second", D.Small {})
    local items = { x, y }
    local Row = F.row:extend { gap = 4 }
    local declaration = Row { children = items }
    items[1] = nil
    local _, root = T.mount(declaration)
    assert(root:part("first") == root:child(1) and root:child(2):bounds().x == 84)
    local copy = declaration:describe()
    assert(copy.children[1].name == "first" and copy.parts.second.kind == "component")
    T.reject(function() Row { x, children = { y } } end, "layout", "mix")
    T.reject(function() Row { [1] = x, [3] = y } end, "missing child 2")
    T.reject(function() Row { x, F.column { x } } end, "duplicate", "first")
    T.reject(function() Row { children = { foo = y } } end, "ordinal")
    T.reject(function() Row { "bad" } end, "children[1]")
end

local function replace()
    local P = F.props
    local Panel = F.component {
        properties = { spacing = F.number { default = 3, min = 0 } },
        body = F.part("list", F.row {
            gap = P.spacing, F.part("a", D.Small {}), F.part("b", D.Small {}),
        }),
    }
    local Vertical = Panel:extend { parts = { list = F.replace(F.column), b = { width = 95 } } }
    local _, root = T.mount(Vertical { spacing = 8 })
    assert(root:part("b"):bounds().y == 14 and root:bounds().width == 95)
    local _, original = T.mount(Panel {})
    assert(original:part("b"):bounds().x == 83 and original:bounds().width == 163)
    T.reject(function() Panel:extend { parts = { list = F.replace(D.Small) } } end, "children")
end

local function bound_size()
    local Panel = F.component {
        properties = { size = F.number { min = 0, default = 100 } },
        body = F.part("frame", F.row {
            width = F.props.size,
            F.part("bar", F.meter { width = F.props.size }),
        }),
    }
    local _, live = T.mount(Panel {})
    local function check(expected)
        assert(live:bounds().width == expected)
        assert(live:part("frame"):bounds().width == expected)
        assert(live:part("bar"):part("bar"):bounds().width == expected)
    end
    check(100)
    live:set("size", 0)
    check(0)
    live:set("size", 32)
    check(32)
    local Fixed = F.component {
        properties = { size = F.number { min = 0, default = 100 } },
        body = F.row { width = F.props.size, F.meter {} },
    }
    local _, fixed = T.mount(Fixed {})
    assert(fixed:bounds().width == 100)
end

local function spread()
    local item = D.Small {}
    local Strip = D.Spread { item, item, item }:extend { width = 140 }
    local ui, v = T.mount(Strip {})
    assert(v:child(1):bounds().x == 0 and v:child(2):bounds().x == 30 and v:child(3):bounds().x == 60)
    assert(v:explain_bounds().desired.width == 176)
    v:set("width", 200)
    assert(v:child(2):bounds().x == 48 and v:child(3):bounds().x == 96)
    assert(ui:stats().sizes == 8 and ui:stats().arrangements == 2)
    local _, fresh = T.mount(Strip { width = 200 })
    assert(v:child(3):bounds().x == fresh:child(3):bounds().x)
    v:set("width", 0)
    assert(v:bounds().width == 0 and v:child(3):bounds().x == 0)
    assert(v:child(3):explain_bounds().outside and v:explain_bounds().overflow)
    local _, empty = T.mount(D.Spread {})
    local _, single = T.mount(D.Spread { item })
    assert(empty:bounds().width == 0 and single:child(1):bounds().x == 0)
    v:child(2):set("width", 81)
    T.reject(function() v:bounds() end, "root", "measure", "equal")
    assert(v:child(2):bounds().width == 80)
end

return function()
    structure()
    replace()
    bound_size()
    spread()
end
