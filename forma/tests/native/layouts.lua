-- Compare native pixels across live and baked rows under a translated host.
-- Exercise overlap, retained text anchors and errors within a nested Canvas.
local g = love.graphics
local D = require("tests.layout.definitions")

local function draw_at(ui, y)
    g.push()
    g.translate(0, y)
    ui:draw()
    g.pop()
end

local function pixels(data)
    local function sample(x, y, green, alpha)
        local _, value, _, opacity = data:getPixel(5 + x, 3 + y)
        assert(math.abs(value - green) < 0.01 and opacity == (alpha or 1),
            ("layout (%d,%d) green=%.3f alpha=%.3f"):format(x, y, value, opacity))
    end
    sample(119, 4, 0.8)
    sample(120, 4, 0.15)
    sample(163, 4, 0, 0)
    sample(168, 4, 0.8)
    sample(207, 4, 0.8)
    sample(208, 4, 0.15)
    sample(248, 4, 0, 0)
    sample(103, 22, 0, 0)
    sample(108, 22, 0.8)
    sample(127, 22, 0.8)
    sample(128, 22, 0.15)
    sample(29, 42, 0.15)
    sample(30, 42, 0.8)
    sample(59, 42, 0.8)
    sample(119, 42, 0.8)
    sample(120, 42, 0.15)
end

local function text(F)
    local Word = F.visual { width = 96, height = 20, draw = function(_, region)
        local font = g.getFont()
        g.print("Guard", 2, 0)
        region("guard", 2, 0, font:getWidth("Guard"), font:getHeight())
    end }
    local ui = F.new()
    ui:mount(F.bake(F.row { padding = 2, Word {} }))
    draw_at(ui, 54)
    draw_at(ui, 78)
    assert(ui:hit(5, 3) == "guard" and not ui:hit(1, 3))
    assert(ui:stats().bakes == 1 and ui:stats().reuses == 1)
    ui:release_bakes()
end

local function fail(F)
    local depth = g.getStackDepth()
    local Broken = F.visual { width = 10, height = 10, draw = function()
        g.push()
        g.translate(2, 3)
        g.setColor(1, 0, 0)
        error("sibling error")
    end }
    local ui = F.new()
    ui:mount(F.bake(F.row { D.Small {}, Broken {} }))
    local ok, message = pcall(ui.draw, ui)
    assert(not ok and tostring(message):find("sibling error", 1, true))
    assert(g.getStackDepth() == depth and ui:stats().bakes == 0)
    ui:release_bakes()
end

local function verify(F, Readout, host)
    local canvas = g.newCanvas(270, 110, { dpiscale = 1 })
    local ui, strip = F.new(), F.new()
    local root = ui:mount(Readout { amount = 0.75, reserve = 0.5 })
    strip:mount(D.Spread { width = 140,
        D.Small { value = 0.25 }, D.Small { value = 0.5 }, D.Small { value = 0.75 } })
    g.setCanvas(canvas)
    g.clear(0, 0, 0, 0)
    g.origin()
    g.translate(5, 3)
    g.setColor(1, 0.5, 0, 1)
    ui:draw()
    host(canvas)
    root:part("main"):set("width", 100)
    root:set("reserve", 0.25)
    draw_at(ui, 20)
    draw_at(strip, 40)
    text(F)
    host(canvas)
    fail(F)
    host(canvas)
    g.setCanvas()
    pixels(canvas:newImageData())
    ui:release_bakes()
    canvas:release()
end

return function(F, host)
    verify(F, D.readout(F.row), host)
    verify(F, F.bake(D.readout(D.row { measure = 0, arrange = 0 })), host)
end
