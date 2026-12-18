-- Verify actual cached pixels follow the same translated and scaled pose
-- as picking. Reordering retains each surface and the host's graphics state.
local g = love.graphics
local App = require("tests.support.applications.motion")

local function sample(data, x, y, expected)
    local red, green, _, alpha = data:getPixel(x + 5, y + 3)
    if expected == "green" then assert(green > 0.99 and red < 0.01 and alpha > 0.99)
    elseif expected == "red" then assert(red > 0.99 and green < 0.01 and alpha > 0.99)
    else assert(alpha == 0, "unexpected coverage at " .. x .. ", " .. y) end
end

local function verify(F, api, host)
    local canvas = g.newCanvas(100, 64, { dpiscale = 1 })
    local ui = F.new()
    local item = api.layer { body = App.tile {}, transitions = { offset_x = api.transition { duration = 1 } } }
    local row = ui:mount(F.bake(F.row { F.key("A", item), F.key("B", item) }))
    local b = row:item("B")
    b:child(1):set("selected", true)
    g.setCanvas(canvas)
    g.clear(0, 0, 0, 0)
    g.origin()
    g.translate(5, 3)
    g.setColor(1, 0.5, 0, 1)
    ui:draw()
    b:set("offset_x", 100)
    ui:advance(0.5)
    row:reconcile { "B", "A" }
    b:set("scale", 2)
    b:set("offset_y", 12)
    ui:draw()
    host(canvas)
    assert(ui:hit(69, 27) == "tile" and not ui:hit(70, 27))
    b:set("offset_x", 20)
    ui:advance(0.5)
    b:set("offset_y", 36)
    b:set("hit", "layout")
    ui:draw()
    host(canvas)
    assert(ui:hit(1, 1) == "tile" and not ui:hit(36, 37))
    assert(ui:stats().bakes == 2 and ui:stats().reuses == 4)
    g.setCanvas()
    local data = canvas:newImageData()
    sample(data, 15, 3, "red")
    sample(data, 51, 13, "green")
    sample(data, 68, 26, "green")
    sample(data, 70, 26)
    sample(data, 36, 37, "green")
    sample(data, 34, 37)
    ui:release_bakes()
    canvas:release()
end

return function(F, host)
    verify(F, F, host)
    verify(F, App, host)
end
