-- Drive host time deterministically and verify the boundaries between
-- presence, admission, explicit departure, grace and controller replacement.
local Porta = require("porta")
local game = require("tests.support.provider")

local function fixture(policy, fallback)
    local provider, counts = game()
    local time, events = 0, {}
    local host = Porta.create { provider = provider, policy = policy,
        clock = function() return time end, status = function(event) events[#events + 1] = event end,
        players = { Porta.human { fallback = fallback }, Porta.human(), audience = Porta.spectator() } }
    return host, function(now) time = now end, events, counts
end

local function pauses()
    local policy = { reconnect = { grace = 10, during = "pause", expiry = "release" } }
    local host, clock, events = fixture(policy)
    policy.reconnect.grace = 999
    local _, _, left = host:bind(1)
    local _, _, right = host:bind(2)
    local _, _, audience = host:bind("audience")
    assert(audience:disconnect() and not host:inspect().paused)
    assert(left:disconnect() and right:disconnect() and host:inspect().paused)
    assert(host:inspect().participants[1].reservation.expires == 10)
    local exchange = left:reconnect()
    local page = Porta.connect(exchange):page()
    local ok, reason = page:submit(page.rows[1])
    assert(not ok and reason == "paused")
    host:pause()
    assert(right:reconnect() and host:inspect().paused)
    host:resume()
    assert(not host:inspect().paused and page:submit(page.rows[1]))
    clock(10)
    assert(not audience:reconnect() and not host:inspect().closed)
    assert(events[#events].status == "expired")
    host:close()
end

local function heartbeat()
    local host, clock, events, counts = fixture {
        heartbeat = { interval = 3, timeout = 8 }, reconnect = { grace = 5 },
    }
    local _, _, socket = host:bind(1)
    local localPlayer = host:client(2)
    clock(3)
    assert(host:update() and host:update() and #events == 1 and events[1].status == "ping")
    assert(socket:seen())
    clock(10)
    host:update()
    assert(events[2].sequence == 2)
    clock(11)
    host:update()
    assert(events[3].status == "reconnecting" and events[3].expires == 16)
    assert(localPlayer:view().seat == 2)
    clock(16)
    local ok, reason = socket:reconnect()
    assert(not ok and reason == "reservation expired" and counts.closed == 1)
    assert(host:inspect().closed and events[4].closed)
    assert(not localPlayer:view() and not host:update())
end

local function departures()
    local host, clock, events = fixture({ reconnect = { grace = 2 } },
        Porta.bot(function(page) return page.rows[1] end))
    local _, _, socket = host:bind(1)
    assert(socket:disconnect())
    clock(2)
    host:update()
    assert(events[2].replaced and host:inspect().participants[1].kind == "bot" and not host:bind(1))
    assert(host:advance().revision == 1 and not socket:reconnect())
    host:close()
    local second = fixture { leave = "close", reconnect = { grace = 20 } }
    local _, _, leaver = second:bind(1)
    assert(leaver:leave() and second:inspect().closed and not leaver:reconnect())
end

local function budget()
    local host, clock = fixture { requests = { limit = 2, window = 5 } }
    local left = Porta.connect(host:bind(1))
    local row = left:actions()[1]
    assert(left:preview(row))
    local value, reason = left:submit(row)
    assert(not value and reason == "request limit" and not left:pending())
    assert(Porta.connect(host:bind(2)):view().seat == 2)
    clock(5)
    assert(left:submit(row).revision == 1)
    host:close()
end

local function throttledRetry()
    local host, clock, _, counts = fixture { requests = { limit = 2, window = 5 } }
    local exchange, _, socket = host:bind(1)
    local lost
    local client = Porta.connect(function(request)
        local response = exchange(request)
        if request.kind == "submit" and not lost then
            lost = true
            return nil, "lost"
        end
        return response
    end)
    assert(not client:submit(client:actions()[1]) and counts.revision == 1)
    local value, reason = client:retry()
    assert(not value and reason == "request limit" and client:pending())
    clock(5)
    assert(client:retry().revision == 1 and counts.revision == 1)
    assert(socket:seen())
    local usage = socket:activity()
    assert(usage.requests == 4 and usage.commits == 1 and usage.limited == 1)
    host:close()
end

throttledRetry()
assert(not pcall(fixture, { reconnect = { grace = -1 } }))
assert(not pcall(fixture, { heartbeat = { interval = 5, timeout = 5 } }))
assert(not pcall(fixture, { reconnect = { grace = 1, durring = "pause" } }))
pauses()
heartbeat()
departures()
budget()
print("Pause ownership, expiry boundaries, liveness, bot takeover and per-peer budgets passed")
