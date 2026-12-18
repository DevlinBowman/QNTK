-- Use one screen and one interaction sequence locally, over a delayed link
-- and from recorded data. No Strata installation or real window is needed.
love = {}
package.path = package.path .. ";../forma/?.lua"
local F = require("forma")
local fixture = require("tests.support.graphics.text")
local graphics, font = fixture.graphics(), fixture.font(12)
graphics.getFont = function() return font end
local Porta = require("porta")
local controls = require("porta.forma")
local game = require("tests.support.provider")

local function session()
    local provider, counts = game()
    return Porta.create { provider = provider, players = {
        Porta.human(), Porta.bot(function(page) return page.rows[1] end),
    } }, counts
end

local function screen(client, advance)
    local ui, rows, receipts, invoke = F.new(), {}, {}, {}
    local panel = controls {
        client = client, ui = ui, font = font,
        control = function(kind, row, choose)
            if kind == "submit" then
                rows[#rows + 1] = row.route
                invoke[#invoke + 1] = choose
            end
        end,
        accepted = function(receipt) receipts[#receipts + 1] = receipt.revision end,
    }
    panel:bind(ui:mount(panel.body))
    local input = panel:input(ui)
    ui:draw()
    assert(rows[1] == "1/0" and input:press(3, 4) and input:release(3, 4))
    assert(rows[2] == "1/0/child" and #receipts == 0)
    assert(advance())
    assert(#rows == 3 and rows[3] == "1/1")
    invoke[2]()
    assert(#rows == 3 and #receipts == 0)
    invoke[3]()
    assert(#rows == 4 and rows[4] == "1/2" and #receipts == 1 and receipts[1] == 2)
    ui:draw()
    local solves = ui:stats().solves
    for _ = 1, 30 do ui:draw() end
    assert(ui:stats().solves == solves)
    ui:unmount()
    invoke[4]()
    assert(#receipts == 1)
end

local function localAndRecorded()
    local host, counts = session()
    local client, events = host:record(1)
    screen(client, function() return host:advance() end)
    assert(counts.revision == 2 and #events == 6)
    local reads = counts.reads
    host:invalidate()
    assert(counts.reads == reads and #events == 7)
    host:close()
    local playback = Porta.replay(events)
    screen(playback, function() return playback:advance() end)
    assert(playback:advance() and not playback:advance())
    playback:close()
end

local function delayed()
    local host, counts = session()
    local change
    local exchange = host:bind(1, function(notice) change = notice end)
    local client = Porta.connect(exchange)
    screen(client, function()
        assert(host:advance() and change)
        assert(client:notify(change))
        return client:notify(change) == false
    end)
    assert(counts.revision == 2)
    client:close()
    host:close()
end

local function retire()
    local host, counts = session()
    local client, ui = host:client(1), F.new()
    local held = setmetatable({}, { __mode = "v" })
    for i = 1, 30 do
        local actions = {}
        local panel = controls { client = client, font = font, ui = ui,
            control = function(kind, _, invoke) actions[kind] = invoke end }
        panel:bind(ui:mount(panel.body))
        held[i] = panel
        local old = actions.submit
        actions.expand()
        local child = actions.submit
        actions.back()
        old()
        child()
        assert(counts.revision == 0, "a retired control submitted after Back")
        ui:unmount()
        actions.submit()
    end
    collectgarbage("collect")
    collectgarbage("collect")
    assert(not next(held) and counts.revision == 0)
    local before = counts.reads
    host:invalidate()
    assert(counts.reads == before)
    host:close()
end

localAndRecorded()
delayed()
retire()
assert(not package.loaded["lua.player"] and not package.loaded["lua.strata"])
print("Forma local, recorded and delayed handoffs, stale controls and unmount passed")
