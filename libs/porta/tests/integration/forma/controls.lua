-- Drive default, replaced and expanded controls through Forma's own test graphics.
love = {}
package.path = package.path .. ";../forma/?.lua"
local F = require("forma")
local fixture = require("tests.support.graphics.text")
local g, font = fixture.graphics(), fixture.font(12)
g.getFont = function() return font end
local Porta = require("porta")
local controls = require("porta.forma")
local provider, counts = require("tests.support.provider")()
local session = Porta.create { provider = provider, players = { Porta.human() } }
local kit, ui = F.controls { font = font }, F.new()
local custom = 0
local widget = controls {
    client = session:client(1), kit = kit,
    control = function(kind, row, invoke, id)
        if row.name == "Child" then
            return kit:button { id = id, label = "Choose", clicked = function()
                custom = custom + 1
                invoke()
            end }
        end
    end,
}
widget:bind(ui:mount(widget.body))
local input = widget:input(ui)
local function click()
    ui:draw()
    assert(input:press(3, 4) and input:release(3, 4))
end
click()
assert(counts.revision == 0)
click()
assert(custom == 1 and counts.revision == 1)
ui:draw()
local reads, solves = counts.reads, ui:stats().solves
for _ = 1, 30 do ui:draw() end
assert(reads == counts.reads and ui:stats().solves == solves)
ui:unmount()
session:close()
print("Forma expansion, custom selection, idle draws and disposal passed")
