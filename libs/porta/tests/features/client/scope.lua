-- Check page ownership and the lifetime of scoped operations.
local Porta = require("porta")
local game = require("tests.support.provider")
local session = require("tests.support.session")
local fixture, check = session.fixture, session.check

local function scope()
    local provider = game()
    provider.observe = nil
    assert(not pcall(Porta.create, { provider = provider, players = { Porta.spectator() } }))
    local host, counts = fixture()
    local left, right = host:client("left"), host:client("right")
    local page = left:page()
    page.state.view.count = 95
    assert(left:view().count == 0 and counts.reads == 1)
    local other = right:actions()[1]
    check("stale view", left:submit(other))
    check("unavailable", page:submit(other))
    check("invalid input", page:submit { answer = "other", route = page.rows[1].route })
    local watcher = host:client("public"):page()
    assert(#watcher.rows == 0 and not watcher.state.view.seat and watcher.state.view.count == 0)
    check("read only", watcher:submit(page.rows[1]))
    local child = left:choices(page.rows[1]).routes[1]
    assert(left:preview(child).view.count == 1 and counts.revision == 0)
    assert(left:submit(child).revision == 1)
    check("stale view", page:submit(child))
    check("stale view", right:submit(other))
    assert(right:view().count == 1)
    host:close()
    host:close()
    check("closed", left:view())
    check("closed", host:client("left"))
    assert(counts.closed == 1)
end

local function named()
    local closed = 0
    local client = Porta.scope({
        view = function() return 17 end,
        forbidden = error,
        close = function() closed = closed + 1 end,
    }, { "view", "undo" })
    local view = client.view
    assert(view() == 17 and not client.undo and not client.forbidden)
    client.close()
    client.close()
    check("closed", view())
    assert(closed == 1)
end

scope()
named()
