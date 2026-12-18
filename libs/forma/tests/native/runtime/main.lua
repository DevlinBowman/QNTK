-- Exercise the two public meter definitions on a native LÖVE canvas, then
-- return a process status. No input, screenshots or files are required.
local g = love.graphics

local function assert_host(canvas)
    local x, y = g.transformPoint(0, 0)
    local r, green, b, a = g.getColor()
    assert(x == 5 and y == 3, "host transform changed")
    assert(r == 1 and math.abs(green - 0.5) < 0.005 and b == 0 and a == 1, "host color changed")
    assert(g.getCanvas() == canvas, "host canvas changed")
end

local function test_failure(F, Meter, canvas)
    local Broken = F.visual {
        properties = { value = 0 },
        draw = function()
            g.translate(11, 17)
            g.setColor(0, 0, 0)
            error("intentional visual error")
        end,
    }
    local ui = F.new()
    ui:mount(Meter { parts = { bar = F.replace(Broken) } })
    local ok, message = pcall(ui.draw, ui)
    assert(not ok and tostring(message):find("intentional visual error", 1, true))
    assert_host(canvas)
end

local function draw_at(ui, y)
    g.push()
    g.translate(0, y)
    ui:draw()
    g.pop()
end

local function paint_fixture(F, Meter, app, canvas)
    local regular, compact, segmented = F.new(), F.new(), F.new()
    local Small = Meter:extend { width = 80, height = 6 }
    regular:mount(Meter { value = 0.75 })
    local live = compact:mount(Small { value = 0.5 })
    local ticks = segmented:mount(Small { parts = { bar = F.replace(app.ticks) }, value = 0.5 })
    g.setCanvas(canvas)
    g.clear(0, 0, 0, 0)
    g.origin()
    g.translate(5, 3)
    app.paint(0, 70, 20, 4, 0.5)
    g.setColor(1, 0.5, 0, 1)
    regular:draw()
    assert_host(canvas)
    draw_at(compact, 20)
    live:set("value", 0.25)
    draw_at(compact, 30)
    draw_at(segmented, 40)
    ticks:set("value", 0.25)
    draw_at(segmented, 50)
    test_failure(F, Meter, canvas)
    app.paint(0, 80, 20, 4, 0.5)
    g.setCanvas()
end

local function check_pixels(data)
    local function sample(x, y, green, alpha)
        local _, actual, _, opacity = data:getPixel(x + 5, y + 3)
        assert(math.abs(actual - green) < 0.01 and opacity == alpha,
            ("pixel (%d,%d) green=%.3f alpha=%.3f"):format(x, y, actual, opacity))
    end
    sample(-1, 0, 0, 0)
    sample(119, 11, 0.8, 1)
    sample(120, 11, 0.15, 1)
    sample(159, 0, 0.15, 1)
    sample(160, 0, 0, 0)
    sample(39, 25, 0.8, 1)
    sample(40, 25, 0.15, 1)
    sample(39, 26, 0, 0)
    sample(19, 30, 0.8, 1)
    sample(20, 30, 0.15, 1)
    sample(38, 40, 0.5, 1)
    sample(40, 40, 0, 0)
    sample(18, 50, 0.5, 1)
    sample(20, 50, 0, 0)
    sample(9, 70, 0.8, 1)
    sample(9, 80, 0.8, 1)
end

local function verify()
    package.path = love.filesystem.getSource() .. "/../../../?.lua;" .. package.path
    local draw, update, load = love.draw, love.update, love.load
    local F = require("forma")
    local app = require("tests.support.applications.meter")
    for _, meter in ipairs({ F.meter, app.meter }) do
        local canvas = g.newCanvas(192, 96, { dpiscale = 1 })
        paint_fixture(F, meter, app, canvas)
        assert(draw == love.draw and update == love.update and load == love.load, "callback replaced")
        check_pixels(canvas:newImageData())
    end
    require("tests.native.runtime.layouts")(F, assert_host)
    require("tests.native.runtime.typography")(F, assert_host)
    require("tests.native.runtime.motion")(F, assert_host)
    require("tests.native.runtime.playback")(F, assert_host)
    require("tests.native.runtime.surfaces")(F, assert_host)
end

function love.load()
    local ok, problem = xpcall(verify, debug.traceback)
    g.setCanvas()
    print(ok and "PASS Forma native meters, layouts, typography, inline icons, transitions, playback receipts, departures, managed sprites, materials, keyed layers, pixels and host isolation" or problem)
    love.event.quit(ok and 0 or 1)
end
