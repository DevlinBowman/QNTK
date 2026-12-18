-- Compare the native retained face with its replacement, then verify
-- independent holds and the difference between window and Canvas draws.
local g = love.graphics
local Tile = require("tests.support.applications.motion").tile

local function read(canvas, host)
    host(canvas)
    g.setCanvas()
    local image = canvas:newImageData()
    g.setCanvas(canvas)
    return image
end

local function holds(F, canvas, host)
    local ui = F.new()
    local row = ui:mount(F.row { F.bake(Tile {}), F.bake(Tile { selected = true }) })
    local p, second = F.player(ui), row:child(2)
    local a = p:play(F.presented(row), { owner = row, hide = { second } })
    local b = p:play(F.wait("ready"), { owner = row, hide = { second } })
    g.clear(0, 0, 0, 0)
    assert(not p:draw())
    local pixels = read(canvas, host)
    assert(select(4, pixels:getPixel(6, 4)) == 1 and select(4, pixels:getPixel(16, 4)) == 0)
    g.setCanvas()
    local receipt = p:draw()
    assert(receipt and p:acknowledge(receipt) and a:status() == "finished")
    g.setCanvas(canvas)
    p:draw()
    assert(select(4, read(canvas, host):getPixel(16, 4)) == 0)
    assert(b:signal("ready"))
    p:draw()
    local _, green = read(canvas, host):getPixel(16, 4)
    assert(green > 0.99 and ui:hit(11, 1) == "tile")
    ui:release_bakes()
end

return function(F, host)
    local canvas = g.newCanvas(72, 32, { dpiscale = 1 })
    g.setCanvas(canvas)
    g.origin()
    g.translate(5, 3)
    g.setColor(1, 0.5, 0, 1)
    local function inspect()
        local pixels = read(canvas, host)
        local red, green = pixels:getPixel(6, 4)
        local oldRed, oldGreen = pixels:getPixel(26, 4)
        assert(red > 0.99 and green == 0 and oldRed == 0 and oldGreen > 0.99)
        assert(select(4, pixels:getPixel(16, 4)) == 0)
    end
    for _, api in ipairs({ F, (require("tests.support.applications.playback")) }) do
        require("tests.features.playback.departure")(api, inspect)
    end
    holds(F, canvas, host)
    g.setCanvas()
    canvas:release()
end
