-- Test application admission and shared recovery across multiple handles,
-- including failed publication, malformed backups and loss of both copies.
local Memoria = require("memoria")
local function expect(code, value, issue)
    assert(value == nil and issue.code == code, "Expected " .. code .. ", got " .. tostring(issue))
end

local number = {
    encode = tostring,
    decode = function(bytes) return tonumber(bytes), "Expected a number" end,
}
local layout = { wallet = number, cards = number }

local function records()
    local store = Memoria.open { backend = Memoria.memory() }
    local record = store:record("score", number)
    assert(record:save(1))
    expect("codec", record:save("invalid"))
    local other = store:record("score", number)
    assert(other:load() == 1)
    assert(record:save(2))
    expect("stale", other:save(3))
    local source = Memoria.open { backend = Memoria.memory() }
    assert(source:save("score", "invalid"))
    local backup = assert(source:backup("score"))
    expect("codec", record:restore(backup))
    assert(record:load() == 2)
    local replacing = store:record("score", number)
    assert(replacing:observe().generation == 2)
    assert(record:save(4))
    expect("stale", replacing:save(5))
    assert(replacing:observe())
    assert(replacing:save(6))
    assert(record:load() == 6)
end

local function groups()
    local backend = Memoria.memory()
    local store = Memoria.open { backend = backend }
    local group = store:group("game", layout)
    expect("unread", group:save { wallet = 10 })
    expect("missing", group:load())
    assert(group:save { wallet = 10, cards = 0 })
    local backup = assert(group:backup())
    local first, rival = group:section("wallet"), group:section("wallet")
    local other = store:group("game", layout)
    assert(other:load())
    assert(first:save(8))
    expect("stale", rival:save(7))
    expect("stale", other:save { cards = 4 })
    assert(rival:load() == 8)
    assert(rival:save(9))
    expect("codec", group:save { wallet = 0, cards = "invalid" })
    expect("invalid", group:save { bonus = 1 })
    expect("invalid", group:replace { wallet = 12 })
    assert(group:snapshot().wallet == 9)
    assert(group:save { wallet = 4, cards = 5 })
    backend.files["game.b"] = "truncated"
    local recovered, info = other:load()
    assert(info.degraded and recovered.wallet == 9 and recovered.cards == 0)
    assert(other:restore(backup))
    expect("stale", group:save { wallet = 3 })
    assert(group:load().wallet == 10)
    expect("stale", first:load())
    backend.files["game.a"], backend.files["game.b"] = nil, nil
    local fresh = store:group("game", layout)
    expect("corrupt", fresh:load())
    expect("corrupt", store:save("game", "danger"))
    assert(fresh:restore(backup))
    assert(fresh:snapshot().wallet == 10)
end

local function faults()
    local backend = Memoria.memory()
    local store = Memoria.open { backend = backend, max_bytes = 90 }
    local group = store:group("game", layout)
    expect("missing", group:load())
    assert(group:save { cards = 0, wallet = 5 })
    local hostile = Memoria.open { backend = Memoria.memory() }
    for _, bytes in ipairs { "Sections/1\nwallet 1\n1wallet 1\n2", "Sections/1\nother 1\n1",
        "Sections/1\ncards 1\nx" } do
        assert(hostile:save("game", bytes))
        expect("codec", group:restore(assert(hostile:backup("game"))))
    end
    assert(group:load().wallet == 5)
    local publish = backend.publish
    function backend:publish(stage, target)
        publish(self, stage, target)
        error("lost acknowledgement")
    end
    expect("uncertain", group:save { wallet = 1, cards = 4 })
    expect("uncertain", group:snapshot())
    expect("uncertain", group:save { wallet = 3 })
    backend.publish = publish
    local actual = assert(group:load())
    assert(actual.wallet == 1 and actual.cards == 4)
    expect("invalid", store:save_from("partial", function(write)
        assert(write("prefix"))
        assert(not pcall(write, string.rep("z", 100)))
        return true
    end))
    expect("missing", store:load("partial"))
end

records()
groups()
faults()
