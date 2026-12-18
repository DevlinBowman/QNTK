-- Check byte limits, valid keys and streaming against the same binary contract.
local Memoria = require("memoria")
local support = require("tests.support.store")
local open, expect = support.open, support.expect

local function binary()
    local backend = Memoria.memory()
    local store = open(backend, "v1", 8)
    for _, key in ipairs { "", "../escape", "a.b", "A", "/a", "a\0b", string.rep("a", 81) } do
        expect("key", store:save(key, "invalid"))
    end
    assert(not next(backend.files))
    expect("missing", store:load("test"))
    assert(store:save("test", "").generation == 1)
    assert(store:load("test") == "")
    assert(store:save("test", "\0a\255\n").size == 4)
    local bytes, info = open(backend, "v1"):load("test")
    assert(bytes == "\0a\255\n" and info.generation == 2 and info.format == "v1")
    info.generation = -1
    assert(store:inspect("test").generation == 2)
    expect("limit", store:save("test", "123456789"))
    expect("invalid", store:save("test", {}))
    expect("format", open(backend, "v2"):load("test"))
    expect("format", open(backend, "v2"):save("test", "wrong"))
    assert(store:load("test") == bytes)
end

local function streams()
    local store = open(Memoria.memory())
    local chunk = string.rep("abcd", 32768)
    local info = assert(store:save_from("long", function(write)
        for _ = 1, 4 do assert(write(chunk)) end
        return 4 * #chunk
    end))
    assert(info.size == #chunk * 4)
    assert(store:load_into("long", function(read, n)
        for _ = 1, n / #chunk do assert(read(#chunk) == chunk) end
        return true
    end))
    expect("length", store:load_into("long", function(read) return read(1) end))
    expect("length", store:load_into("long", function(read, n) return read(n + 1) end))
    expect("length", store:save_from("long", function(write) write("a") return 2 end))
    expect("callback", store:save_from("long", function(write) write("a") error("stopped") end))
    expect("callback", store:save_from("long", function() return nil, "cancelled" end))
    assert(store:inspect("long").generation == 1)
end

local crc = require("memoria.format.checksum")()
crc("1234")
crc("56789")
assert(crc() == "cbf43926")

binary()
streams()
