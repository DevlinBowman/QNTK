-- Check stale generations and nested operations on independent record keys.
local Memoria = require("memoria")
local support = require("tests.support.store")
local open, expect = support.open, support.expect

local function writers()
    local backend = Memoria.memory()
    local first, second = open(backend), open(backend)
    expect("missing", second:load("game"))
    assert(first:save("game", "one"))
    expect("stale", second:save("game", "lost"))
    local fresh = open(backend)
    assert(fresh:inspect("game"))
    expect("unread", fresh:save("game", "blind"))
    assert(second:load("game") == "one")
    assert(first:save_from("game", function(write)
        expect("busy", second:save("game", "racing"))
        assert(second:save("different", "independent"))
        return write("two")
    end))
    expect("stale", second:save("game", "lost"))
    assert(second:load("game") == "two")
    assert(second:save("game", "three"))
    expect("stale", first:save("game", "lost"))
end

writers()
