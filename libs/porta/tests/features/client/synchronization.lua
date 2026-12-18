-- Challenge a single seat's change feed with external commits, reordered
-- delivery, interrupted receipts and revoked controllers, without graphics.
local Porta = require("porta")
local game = require("tests.support.provider")

local function fixture(diagnostic)
    local provider, counts = game()
    local host = Porta.create { provider = provider, diagnostic = diagnostic, players = {
        left = Porta.human(), public = Porta.spectator(),
        right = Porta.bot(function(page) return page.rows[1] end),
    } }
    return host, counts
end

local function failed(expected, result, reason)
    assert(not result and expected == reason, tostring(reason))
end

local function observers()
    local errors, views, public = {}, {}, {}
    local host, counts = fixture(function(kind) errors[#errors + 1] = kind end)
    local left, spectator = host:client("left"), host:client("public")
    local page = left:page()
    assert(spectator:view().count == 0)
    local stop = left:watch(function()
        local p = assert(left:page())
        views[#views + 1] = p.state.view
        failed("publishing", p:submit(p.rows[1]))
    end)
    local broken = left:watch(function() error("broken screen") end)
    spectator:watch(function(reason)
        if reason then return end
        local p = assert(spectator:page())
        public[#public + 1] = p.state.view
        assert(not p.state.view.seat and #p.rows == 0)
    end)
    assert(host:advance().revision == 1)
    assert(#views == 1 and views[1].seat == "left" and views[1].count == 1)
    assert(public[1].count == 1 and errors[1] == "watch")
    failed("stale view", page:submit(page.rows[1]))
    broken()
    assert(left:submit(left:actions()[1]).revision == 2)
    assert(#views == 2 and public[2].count == 2 and #errors == 1)
    stop()
    stop()
    local reads = counts.reads
    assert(host:invalidate() and counts.reads == reads and #views == 2 and #public == 3)
    local closed
    left:watch(function(reason) closed = reason end)
    host:replace("left", Porta.human())
    assert(closed == "closed" and host:client("left") ~= left)
    failed("closed", left:watch(error))
    host:close()
    assert(#errors == 1 and counts.closed == 1)
end

local function reordered()
    local host = fixture()
    local notices, previews, calls, cancelled = {}, {}, 0, 0
    local exchange = host:bind("left", function(change) notices[#notices + 1] = change end)
    local saved, delayed
    local function receive(request)
        if delayed then
            delayed = false
            saved.id = request.id
            return saved
        end
        saved = exchange(request)
        return saved
    end
    local client = Porta.connect(receive, { send = function(request, finish)
        local response = exchange(request)
        previews[#previews + 1] = function() finish(response) end
        return function() cancelled = cancelled + 1 end
    end })
    local row = client:actions()[1]
    assert(client:request_preview(row, function() calls = calls + 1 end))
    client:watch(function(reason) if not reason then calls = calls + 1 end end)
    assert(host:advance() and host:advance())
    for key in pairs(notices[1]) do
        assert(key == "version" or key == "kind" or key == "binding" or key == "generation")
    end
    failed("invalid change", client:notify { version = 1, kind = "invalidate", generation = 0 })
    assert(client:notify(notices[2]) and not client:notify(notices[1]) and not client:notify(notices[2]))
    previews[1]()
    assert(calls == 1 and cancelled == 1)
    failed("stale view", client:submit(row))
    delayed = true
    failed("stale response", client:view())
    assert(client:view().count == 2)
    local other = host:client("right")
    assert(other:view())
    failed("wrong binding", other:notify(notices[2]))
    client:close()
    failed("closed", client:notify(notices[2]))
    host:close()
end

local function uncertain()
    local host, counts = fixture()
    local client, received, withheld
    local exchange = host:bind("left", function(change) assert(client:notify(change)) end)
    client = Porta.connect(function(message)
        local reply = exchange(message)
        if message.kind == "submit" and not withheld then
            withheld = reply
            return nil, "timeout"
        end
        if message.kind == "submit" then return withheld end
        return reply
    end)
    client:watch(function(reason)
        if not reason then received = client:view().count end
    end)
    failed("timeout", client:submit(client:actions()[1]))
    assert(host:advance() and host:advance())
    assert(client:pending() and not received)
    assert(client:retry().revision == 1 and counts.revision == 3 and received == 3)
    client:close()
    host:close()
end

local function play(client, advance)
    local count, changes = 0, 0
    local stop = client:watch(function()
        count = assert(client:view()).count
        changes = changes + 1
    end)
    assert(client:submit(client:actions()[1]).revision == 1 and count == 1)
    assert(advance() and count == 2 and changes == 2)
    stop()
    client:close()
end

local function recorded()
    local host = fixture()
    local client, events = host:record("left")
    play(client, function() return host:advance() end)
    host:close()
    local offline = Porta.replay(events)
    assert(not offline:advance())
    play(offline, function() return offline:advance() end)
    assert(not offline:advance())
end

for _, test in ipairs { observers, reordered, uncertain, recorded } do test() end
assert(not package.loaded.forma and not package.loaded["lua.player"])
print("Porta participant updates, reordered delivery, pending receipts and offline playback passed")
