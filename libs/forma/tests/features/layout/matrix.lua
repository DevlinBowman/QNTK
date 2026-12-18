-- Compare public row implementations against explicit local geometry,
-- fresh mounts and counters for cold, unchanged, coalesced and nested work.
local F = require("forma")
local T = require("tests.support.assertions")
local D = require("tests.support.layouts")
local cases = {}

local function check(v, w, x)
    local b = v:bounds()
    local r = v:part("reserveBar"):bounds()
    assert(b.width == w and b.height == 12)
    assert(r.x == x and r.y == 0 and r.width == 80 and r.height == 6)
end

local function compare(root, declaration)
    local _, fresh = T.mount(declaration)
    for _, part in ipairs({ "main", "reserveBar" }) do
        local current, expected = root:part(part), fresh:part(part)
        local box = current:bounds()
        for name, value in pairs(expected:bounds()) do assert(box[name] == value) end
        assert(current:property("value") == expected:property("value"))
    end
end

function cases.cold(Readout)
    local ui, root = T.mount(Readout { amount = 0.75, reserve = 0.5 })
    local child = root:part("reserveBar")
    assert(ui:stats().solves == 0)
    check(root, 248, 168)
    local explanation = child:explain_bounds()
    assert(explanation.inputs.gap == 8 and explanation.children[1].width == 160)
    explanation.inputs.gap = 55
    check(root, 248, 168)
    local calls = T.draw(ui)
    assert(calls[2].width == 120 and calls[4].width == 40 and calls[4].x == 168)
    for _ = 1, 120 do
        T.draw(ui)
        assert(child == root:part("reserveBar"))
    end
    local stats = ui:stats()
    assert(stats.visits == 6 and stats.measures == 1 and stats.arrangements == 1)
    assert(stats.solves == 1 and stats.paints == 242 and stats.contexts == 2)
    return 1
end

function cases.paint(Readout)
    local ui, root = T.mount(Readout { reserve = 0.5 })
    ui:draw()
    root:set("reserve", 0.25)
    assert(T.draw(ui)[4].width == 20)
    root:set("reserve", 0.25)
    root:set("spacing", 8)
    check(root, 248, 168)
    assert(ui:stats().solves == 1 and ui:stats().sizes == 6)
    compare(root, Readout { reserve = 0.25 })
    return 2
end

function cases.coalesce(Readout)
    local ui, root = T.mount(Readout {})
    root:bounds()
    root:part("main"):set("width", 120)
    root:part("main"):set("width", 100)
    check(root, 188, 108)
    local stats = ui:stats()
    assert(stats.measures == 2 and stats.arrangements == 2 and stats.solves == 2)
    assert(stats.sizes == 10, "unaffected meter and its bar must reuse sizes")
    compare(root, Readout { parts = { main = { width = 100 } } })
    return 3
end

function cases.spacing(Readout)
    local ui, root = T.mount(Readout {})
    root:bounds()
    root:set("spacing", 12)
    check(root, 252, 172)
    local info = root:part("reserveBar"):explain_bounds()
    assert(info.inputs.gap == 12 and info.children[1].width == 160 and info.cause == "root.spacing")
    assert(ui:stats().sizes == 8 and ui:stats().measures == 2)
    compare(root, Readout { spacing = 12 })
    return 3
end

function cases.translation(Readout)
    local ui, root = T.mount(Readout {})
    for i = 1, 120 do
        love.graphics.translate(1, 1)
        local calls = T.draw(ui)
        assert(calls[4].x == 168 + i and calls[4].y == i)
        assert(root:part("reserveBar"):bounds("root").x == 168)
    end
    assert(ui:stats().solves == 1)
    return 1
end

function cases.nesting(Readout)
    local ui, root = T.mount(F.column { padding = 3, gap = 10,
        F.part("first", Readout {}), F.part("last", Readout {}) })
    local a, b = root:part("first"), root:part("last")
    local child = b:part("reserveBar"):part("bar")
    assert(a:part("main") ~= b:part("main"))
    T.reject(function() root:part("main") end, "unknown part")
    local box = child:bounds("root")
    assert(box.x == 171 and box.y == 25)
    a:set("spacing", 12)
    assert(root:bounds().width == 258)
    assert(ui:stats().measures == 5 and ui:stats().arrangements == 5)
    local calls = T.draw(ui)
    assert(calls[8].x == box.x and calls[8].y == box.y)
    assert(child:explain("value").parent.parent.path == "root.parts.last.reserve")
    return 3
end

return function()
    for name, run in pairs(cases) do
        local count = { measure = 0, arrange = 0 }
        for _, Row in ipairs({ F.row, D.row(count) }) do
            love.graphics = require("tests.support.graphics.recorder")()
            local expected = run(D.readout(Row))
            if Row ~= F.row then
                assert(count.measure == expected and count.arrange == expected, name .. " callback count")
            end
        end
    end
end
