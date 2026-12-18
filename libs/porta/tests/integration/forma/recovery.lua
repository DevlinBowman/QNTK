-- Keep a panel mounted across a lost receipt and socket replacement.
-- Only the control which originated the input receives its recovered result.
love = {}
package.path = package.path .. ";../forma/?.lua"
local F = require("forma")
local fixture = require("tests.support.graphics.text")
local graphics, font = fixture.graphics(), fixture.font(12)
graphics.getFont = function() return font end
local Porta = require("porta")
local provider, counts = require("tests.support.provider")()
local host = Porta.create { provider = provider, players = { Porta.human() },
    policy = { reconnect = { grace = 30 } } }
local exchange, _, handle = host:bind(1)
local remote = Porta.remote(function(request)
    local reply = exchange(request)
    if request.kind == "submit" then return nil, "timeout" end
    return reply
end)
local ui, issued, accepted = F.new(), {}, {}
local panel = require("porta.forma") {
    client = remote.client, ui = ui, font = font,
    control = function(kind, row, invoke)
        if kind == "submit" then issued[#issued + 1] = invoke end
    end,
    accepted = function(receipt)
        accepted[#accepted + 1] = receipt.revision
        receipt.revision = -1
    end,
}
panel:bind(ui:mount(panel.body))
ui:draw()
issued[1]()
assert(remote:status().pending and counts.revision == 1 and #accepted == 0)
assert(handle:disconnect() and remote:disconnect())
ui:draw()
assert(remote:status().reconnecting)
local replacement = assert(handle:reconnect())
local restored = assert(remote:recover(replacement))
ui:draw()
assert(restored.receipt.revision == 1 and accepted[1] == 1 and #issued == 2)
issued[1]()
assert(counts.revision == 1 and #accepted == 1)
issued[2]()
assert(counts.revision == 2 and accepted[2] == 2)
ui:unmount()
remote:close()
host:close()
print("Forma retained panel, reconciled receipt and fresh controls passed")
