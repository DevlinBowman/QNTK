-- Challenge geometry publication with rejected plans, changes to conditional
-- dependencies and layout edits whose effects stop at a stable parent size.
local F = require("forma")
local T = require("tests.support.assertions")
local D = require("tests.support.layouts")

local function failures()
    local mounted
    local Broken = F.layout {
        properties = { fault = "" },
        measure = function(m)
            local w, h = m:measure(1)
            if m.props.fault == "context" then return w, h, { retained = m } end
            if m.props.fault == "negative" then return -1, h end
            if m.props.fault == "cycle" then mounted:bounds() end
            if m.props.fault == "write" then mounted:set("width", 40) end
            if m.props.fault == "repeat" then m:measure(1) end
            return w, h
        end,
        arrange = function(a)
            if a.props.fault == "missing" then return end
            if a.props.fault == "foreign" then a:place(2, 0, 0) end
            if a.props.fault == "invalid" then a:place(1, math.huge, 0) end
            if a.props.fault == "immutable" then a.props.fault = "" end
            a:place(1, -4, 0)
            if a.props.fault == "double" then a:place(1, 0, 0) end
        end,
    }
    local ui, root = T.mount(Broken { D.Small {} })
    mounted = root
    assert(root:bounds().width == 80)
    for name, message in pairs({ context = "invalid plan", negative = "invalid size", cycle = "cycle", write = "cannot write",
        missing = "missing child", foreign = "foreign", invalid = "invalid position",
        double = "double placement", immutable = "read-only", ["repeat"] = "double measurement" }) do
        root:set("fault", name)
        root:child(1):set("width", 30)
        T.reject(function() root:bounds() end, "root ", message)
        assert(root:property("fault") == "" and root:child(1):bounds().width == 80)
        assert(root:child(1):bounds().x == -4 and root:bounds().width == 80)
    end
    assert(ui:stats().failures == 10 and ui:stats().solves == 1)
    root:child(1):set("width", 30)
    assert(root:bounds().width == 30)
end

local function phases()
    local counts = { m = 0, a = 0 }
    local Offset = F.layout {
        properties = { left = 2, right = 4, flip = false, extra = 0 },
        measure = function(m)
            counts.m = counts.m + 1
            local w, h = m:measure(1, 100, 10)
            return w, h, { shift = m.props.extra }
        end,
        arrange = function(a, plan)
            counts.a = counts.a + 1
            local x = a.props.flip and a.props.right or a.props.left
            a:place(1, x + plan.shift, 0)
            plan.shift = 999
        end,
    }
    local ui, root = T.mount(F.row { Offset { D.Small {} } })
    local layout = root:child(1)
    local function check(x, m, a)
        assert(layout:child(1):bounds("root").x == x)
        assert(counts.m == m and counts.a == a)
        assert(root:explain_bounds().work.measures == 1)
    end
    check(2, 1, 1)
    layout:set("right", 7)
    check(2, 1, 1)
    layout:set("flip", true)
    check(7, 1, 2)
    layout:set("left", 8)
    check(7, 1, 2)
    layout:set("extra", 3)
    check(10, 2, 3)
    assert(ui:stats().solves == 3)
end

local function host()
    love.graphics = require("tests.support.graphics.recorder")()
    local g = love.graphics
    g.translate(9, 8)
    g.setColor(0, 1, 0)
    local Fail = F.visual { draw = function()
        local x, y = g.transformPoint(0, 0)
        assert(x == 92 and y == 8)
        g.push()
        g.translate(1, 2)
        g.setColor(1, 0, 0)
        error("expected sibling failure")
    end }
    local ui = T.mount(F.row { gap = 3, D.Small {}, Fail {} })
    T.reject(function() ui:draw() end, "expected sibling failure")
    local x, y = g.transformPoint(0, 0)
    assert(x == 9 and y == 8 and g.getStackDepth() == 0 and g.getColor() == 0)
end

return function()
    failures()
    phases()
    host()
end
