-- Exercise the real Porta controls with Forma's headless drawing fixture.
-- The screen receives a single participant client and no game internals.
love = {}
local F = require("forma")
local fixture = require("tests.support.graphics.text")
local controls = require("porta.forma")

return function(client)
    local g, font = fixture.graphics(), fixture.font(12)
    g.getFont = function() return font end
    local ui = F.new()
    local panel = controls { client = client, kit = F.controls { font = font } }
    panel:bind(ui:mount(panel.body))
    local input = panel:input(ui)
    local function draw()
        ui:draw()
    end
    local function click()
        draw()
        assert(input:press(3, 4) and input:release(3, 4))
    end
    return { draw = draw, click = click, close = function() ui:unmount() end }
end
