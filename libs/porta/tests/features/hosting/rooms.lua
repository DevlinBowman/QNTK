-- Check isolated sessions, public and private presence, staged admission,
-- lobby role transfer and return to a waiting room after a terminal departure.
local Porta = require("porta")
local game = require("tests.support.provider")

local function fixture()
    local now, games, opened, events = 0, {}, {}, {}
    local pool = Porta.rooms {
        status = function(event) events[#events + 1] = event end,
        rooms = { "east", "west" }, seats = { "north", "south" },
        policy = { reconnect = { grace = 10 } }, clock = function() return now end,
        start = function(id, loadouts)
            local provider, counts = game()
            games[id], opened[id] = counts, loadouts
            return provider
        end,
    }
    return pool, games, opened, function(t) now = t end, events
end

local first, second = "east", "west"
local function public()
    local pool, games, opened, time = fixture()
    assert(pool:catalog()[1].status == "empty" and not next(games))
    local deck = { kind = "one" }
    local south, _, member = pool:join(second, "A", deck, { seat = "south" })
    deck.kind = "changed"
    assert(not pool:match("A", {}) and not pool:prepare(second))
    assert(not pool:join(second, "B", {}, { seat = "south" }))
    local north, _, partner = pool:match("B", {})
    assert(pool:membership("B").id == second and pool:membership("B").seat == "north")
    local client = Porta.remote(south)
    assert(not client.client:view() and pool:catalog()[2].status == "starting" and not next(games))
    assert(pool:prepare(second) and not pool:prepare(second))
    assert(opened[second].south.kind == "one")
    local other = Porta.connect(north)
    assert(other:submit(other:actions()[1]))
    assert(client.client:view().count == 1)
    local a = pool:match("C", {})
    assert(pool:match("D", {}) and pool:prepare(first) and not pool:match("E", {}))
    assert(Porta.connect(a):view().count == 0 and games[second].revision == 1)
    assert(member:disconnect() and client:disconnect())
    assert(pool:membership("A").reserved and not pool:join(second, "X", {}))
    local exchange, _, restored = member:reconnect()
    assert(client:recover(exchange) and client.client:view().seat == "south")
    assert(restored:disconnect())
    time(10)
    pool:update()
    assert(not restored:reconnect() and not pool:membership("A"))
    assert(pool:membership("B").status == "waiting" and games[second].closed == 1)
    assert(not other:view() and games[first].closed == 0)
    assert(pool:match("E", {}) and pool:prepare(second) and other:view().count == 0)
    assert(partner:leave() and games[second].closed == 1)
    pool:close()
    assert(games[first].closed == 1)
end

local function private()
    local pool, games, _, _, events = fixture()
    local _, _, owner = pool:join(first, "owner", {}, { private = true })
    local publicInfo = pool:catalog()[1]
    assert(publicInfo.status == "invite_only" and not publicInfo.joinable and publicInfo.players == 0)
    assert(not pool:join(first, "stranger", {}))
    assert(pool:match("public", {}) and pool:membership("public").id == second)
    local _, _, guest = pool:join(first, "guest", {}, { private = true })
    assert(pool:prepare(first))
    assert(owner:disconnect() and pool:membership("guest").lobbyHost == "south")
    local exchange, _, back = owner:reconnect()
    assert(exchange and pool:membership("owner").lobbyHost == "south")
    assert(back:disconnect() and guest:disconnect())
    assert(not guest:reconnect() and not back:reconnect() and games[first].closed == 1)
    assert(pool:catalog()[1].status == "empty")
    local _, _, waiter = pool:join(first, "solo", {}, { private = true })
    assert(waiter:disconnect() and not waiter:reconnect() and not pool:membership("solo"))
    assert(events[#events].status == "left" and not events[#events].expires)
    pool:close()
end

public()
private()
print("Room isolation, staged seating, waiting-first allocation, private host transfer and expiry passed")
