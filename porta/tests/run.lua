-- Exercise Porta without installing a game engine, renderer or networking dependency.
local Porta = require("porta")
local game = require("tests.game")

local function fixture()
    local provider, counts = game()
    local host = Porta.create { provider = provider, players = {
        left = Porta.human(), right = Porta.human(), public = Porta.spectator() } }
    return host, counts
end

local function check(expected, result, reason)
    assert(not result and reason == expected, tostring(reason) .. " instead of " .. expected)
end

require("tests.controls")(fixture,check)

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

local function lifecycle()
    local host, counts = fixture()
    local previous = host:client("left")
    local old = previous:page()
    host:replace("left", Porta.bot(function(page) return page.rows[1] end))
    check("closed", old:submit(old.rows[1]))
    host:pause()
    check("paused", host:client("right"):page():submit { route = "right/0" })
    assert(host:advance() == false and counts.revision == 0)
    host:resume()
    assert(host:advance().revision == 1)
    host:replace("left", Porta.human())
    assert(host:advance() == false)
    local bound = host:bind("left")
    assert(host:client("left"):view().count == 1)
    check("disconnected", bound { kind = "read", id = 1, version = 1 })
    host:close()
end

local function uncertain()
    local host, counts = fixture()
    local exchange = host:bind("left")
    local lost
    local client = Porta.connect(function(request)
        local response = exchange(request)
        if request.kind == "submit" and not lost then
            lost = request
            return nil, "timeout"
        end
        return response
    end)
    local row = client:actions()[1]
    check("timeout", client:submit(row))
    check("retry pending", client:submit(row))
    assert(client:retry().revision == 1 and counts.revision == 1)
    lost.input.route = "different"
    assert(exchange(lost).reason == "conflicting retry")
    check("nothing to retry", client:retry())
    check("unsupported version", exchange { version = -1 })
    assert(client:view().count == 1)
    host:close()
end

local function delayed()
    local host = fixture()
    local exchange, pending, seen = host:bind("left"), {}, {}
    local function send(request, finish)
        local reply = exchange(request)
        pending[#pending + 1] = function() finish(reply) end
    end
    local function receive(value) seen[#seen + 1] = value.route end
    local client = Porta.connect(exchange, { send = send })
    local root = client:actions()[1]
    local child = client:choices(root).routes[1]
    assert(client:request_preview(root, receive))
    assert(client:request_preview(child, receive))
    pending[2]()
    pending[1]()
    pending[2]()
    assert(client:request_preview(root, receive))
    assert(client:submit(root))
    pending[3]()
    assert(#seen == 1 and seen[1] == child.route)
    host:close()
end

local function recording()
    local host = fixture()
    local exchange, frames = Porta.record(host:bind("right"))
    local function play(client)
        local action = client:actions()[1]
        assert(client:submit(action))
        assert(client:view().count == 1)
    end
    play(Porta.connect(exchange))
    host:close()
    local player = Porta.replay(frames)
    play(player)
    check("end of recording", player:view())
    local divergent = Porta.replay(frames)
    check("unexpected recorded request", divergent:preview(divergent:actions()[1]))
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

for _, test in ipairs { scope, lifecycle, uncertain, delayed, recording, named } do test() end
assert(not package.loaded["lua.player"] and not package.loaded.forma)
print("Porta isolation, lifecycle, receipts, delayed previews and recording passed")
