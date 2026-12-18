-- Exercise loss on either side of admission and recovery on a new transport.
-- The client keeps its owner and listeners, never its old decision authority.
local Porta = require("porta")
local game = require("tests.support.provider")

local function fixture()
    local provider, counts = game()
    local host = Porta.create { provider = provider, players = {
        left = Porta.human(), right = Porta.bot(function(p) return p.rows[1] end), other = Porta.human(),
    }, policy = { reconnect = { grace = 20 } } }
    return host, counts
end

local function check(reason, value, actual)
    assert(not value and reason == actual, tostring(actual))
end

local function interrupted(accepted)
    local host, counts = fixture()
    local exchange, _, socket = host:bind("left")
    local sent, closed = nil, 0
    local remote = Porta.remote(function(request)
        if request.kind == "read" then return exchange(request) end
        sent = request
        if accepted then assert(exchange(request).value) end
        return nil, "lost"
    end, { close = function() closed = closed + 1 end })
    local client, views = remote.client, {}
    local row = client:actions()[1]
    client:watch(function(reason)
        if reason then views[#views + 1] = reason
        else views[#views + 1] = assert(client:view()).count end
    end)
    check("lost", client:submit(row))
    assert(socket:disconnect() and remote:disconnect() and client:pending())
    check("seat reserved", host:bind("left"))
    check("seat reserved", host:client("left"))
    check("disconnected", client:retry())
    check("disconnected", exchange(sent))
    assert(host:advance())
    local fresh, _, nextSocket = socket:reconnect(function(change) client:notify(change) end)
    check("no reservation", socket:reconnect())
    check("disconnected", socket:disconnect())
    local result = assert(remote:recover(fresh))
    assert(result.status == (accepted and "accepted" or "unconfirmed"))
    assert(not accepted or result.receipt.revision == 1)
    assert(views[1] == "disconnected" and views[2] == counts.revision and #views == 2)
    assert(closed == 1 and not client:pending() and counts.revision == (accepted and 2 or 1))
    check("stale view", client:submit(row))
    assert(fresh(sent).reason == "stale attachment")
    assert(client:submit(client:actions()[1]))
    assert(nextSocket:disconnect() and remote:disconnect())
    local again = assert(nextSocket:reconnect())
    assert(remote:recover(again).status == "current")
    assert(client:view().seat == "left")
    remote:close()
    host:close()
end

local function retry()
    local host, counts = fixture()
    local exchange, _, socket = host:bind("left")
    local attempts, finish, cancelled = 0, nil, 0
    local remote = Porta.remote(exchange, {
        send = function(request, receive)
            local reply = exchange(request)
            finish = function() receive(reply) end
            return function() cancelled = cancelled + 1 end
        end,
        retry = { grace = 20, interval = 2, attempt = function()
            attempts = attempts + 1
            if attempts == 1 then return nil, "offline" end
            return socket:reconnect()
        end },
    })
    local client = remote.client
    local row = client:actions()[1]
    assert(client:request_preview(row, error))
    assert(remote:disconnect() and socket:disconnect())
    finish()
    check("offline", remote:update(0))
    assert(remote:update(1) == false and attempts == 1)
    assert(remote:update(1).status == "current" and cancelled == 1)
    check("stale view", client:submit(row))
    assert(client:view().count == 0 and counts.reads == 2)
    remote:close()
    host:close()
end

local function wrongSeat()
    local host = fixture()
    local left, _, socket = host:bind("left")
    local remote = Porta.remote(left)
    assert(remote.client:view().seat == "left")
    assert(remote:disconnect() and socket:disconnect())
    local right = host:bind("other")
    check("mismatched response", remote:recover(right))
    check("disconnected", remote.client:view())
    local replacement = socket:reconnect()
    assert(remote:recover(replacement))
    assert(remote.client:view().seat == "left")
    remote:close()
    host:close()
end

local function lostCheckpoint()
    local host, counts = fixture()
    local exchange, _, original = host:bind("left")
    local remote = Porta.remote(function(request)
        local reply = exchange(request)
        if request.kind == "submit" then return nil, "lost" end
        return reply
    end)
    local client = remote.client
    check("lost", client:submit(client:actions()[1]))
    assert(original:disconnect() and remote:disconnect())
    local replacement, _, nextHandle = original:reconnect()
    local function lose(request)
        assert(replacement(request).recovery.status == "accepted")
        return nil, "interrupted"
    end
    check("interrupted", remote:recover(lose, { close = function() assert(nextHandle:disconnect()) end }))
    assert(remote:status().pending and remote:status().reconnecting and not original:leave())
    local last = assert(nextHandle:reconnect())
    local result = assert(remote:recover(last))
    assert(result.status == "accepted" and result.receipt.revision == 1 and counts.revision == 1)
    remote:close()
    host:close()
end

local function terminal(expire)
    local host = fixture()
    local exchange, _, socket = host:bind("left")
    local attempts = 0
    local remote = Porta.remote(exchange, { retry = { grace = 4, interval = 1, attempt = function()
        attempts = attempts + 1
        return nil, "rejected", true
    end } })
    assert(remote.client:view())
    assert(socket:disconnect() and remote:disconnect())
    local ok, reason, final = remote:update(expire and 4 or 0)
    assert(not ok and final and remote:status().closed and not remote:status().reconnecting)
    assert(reason == (expire and "reservation expired" or "rejected"))
    assert(attempts == (expire and 0 or 1))
    assert(socket:leave() and not socket:reconnect())
    host:close()
end

lostCheckpoint()
terminal(true)
terminal(false)
interrupted(false)
interrupted(true)
retry()
wrongSeat()
print("Lost inputs and replies, retry pacing, obsolete transports and wrong seats passed")
