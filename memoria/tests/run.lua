-- Exercise the complete storage protocol in memory. Inject failures at
-- the same backend boundaries used for real publication and recovery.
local Memoria = require("memoria")
local function open(backend, format, limit)
    return Memoria.open { backend = backend, format = format, max_bytes = limit }
end

local function expect(code, value, issue)
    assert(value == nil and issue and issue.code == code, "Expected " .. code .. ", got " .. tostring(issue))
    assert(tostring(issue):find(code, 1, true))
end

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

local function recovery()
    local backend = Memoria.memory()
    local store = open(backend)
    assert(store:save("match", "older"))
    assert(store:save("match", "newer"))
    local intact = backend.files["match.b"]
    for n = 0, #intact - 1 do
        backend.files["match.b"] = intact:sub(1, n)
        local data, info = open(backend):load("match")
        assert(data == "older" and info.degraded)
    end
    backend.files["match.b"] = intact .. "trailing junk"
    assert(open(backend, nil, 5):load("match") == "older")
    backend.files["match.b"] = intact:gsub("newer", "bad!!")
    expect("stale", store:save("match", "silent"))
    local value, info = store:load("match")
    assert(value == "older" and info.degraded)
    assert(store:save("match", "fixed"))
    assert(store:load("match") == "fixed")
    backend.files["match.a"] = intact:gsub("Memoria/1", "Memoria/2")
    expect("version", store:load("match"))
    expect("version", store:save("match", "lost"))
end

local function archives()
    local backend = Memoria.memory()
    local store = open(backend, "edition")
    assert(store:save("run", "first"))
    local backup = assert(store:backup("run"))
    assert(store:save("run", "second"))
    expect("key", store:restore("other", backup))
    expect("corrupt", store:restore("run", backup:sub(1, -2)))
    assert(store:load("run") == "second")
    assert(store:restore("run", backup).generation == 3)
    assert(store:load("run") == "first")
    local other = Memoria.memory()
    expect("format", open(other):restore("run", backup))
    assert(open(other, "edition"):restore("run", backup).generation == 1)
    backend.files["run.a"], backend.files["run.b"] = "bad", "bad"
    local recovery = open(backend, "edition")
    expect("corrupt", recovery:load("run"))
    expect("corrupt", recovery:save("run", "new"))
    assert(recovery:restore("run", backup))
    assert(recovery:load("run") == "first")
end

local function interruptions()
    local backend = Memoria.memory()
    local store = open(backend)
    assert(store:save("run", "committed"))
    local write, publish, read = backend.write, backend.publish, backend.read
    function backend:write(name, produce)
        local result = write(self, name, produce)
        self.files[name] = self.files[name]:sub(1, -2)
        return result
    end
    expect("verification", store:save("run", "truncated"))
    assert(not backend.files["run.pending"])
    backend.write = write
    backend.read = function() error("read failure") end
    expect("io", store:save("run", "unknown"))
    backend.read = read
    backend.publish = function() error("before rename") end
    expect("uncertain", store:save("run", "lost"))
    expect("uncertain", store:save("run", "retry"))
    assert(store:load("run") == "committed")
    function backend:publish(stage, target)
        publish(self, stage, target)
        error("lost acknowledgement")
    end
    expect("uncertain", store:save("run", "survived"))
    expect("uncertain", store:save("run", "retry"))
    assert(store:load("run") == "survived")
    backend.publish = publish
    assert(store:save("run", "final").generation == 3)
end

local function versions()
    local backend = Memoria.memory()
    local before, after = open(backend, "v1"), open(backend, "v2")
    assert(before:save("profile", "old"))
    expect("format", after:migrate("profile", "unknown", error))
    expect("callback", after:migrate("profile", "v1", function() return nil, "invalid data" end))
    assert(before:load("profile") == "old")
    local function convert(bytes)
        expect("busy", before:save("profile", "race"))
        return bytes .. " converted"
    end
    assert(after:migrate("profile", "v1", convert).generation == 2)
    assert(after:load("profile") == "old converted")
    expect("format", before:save("profile", "obsolete"))
    expect("format", after:migrate("profile", "v1", convert))
end

require("tests.records")
require("tests.migrations")
local crc = require("memoria.format.checksum")()
crc("1234")
crc("56789")
assert(crc() == "cbf43926")
for _, check in ipairs { binary, streams, writers, recovery, archives, interruptions, versions } do check() end
assert(not package.loaded["lua.strata"] and not package.loaded.porta and not package.loaded.forma)
print("Memoria core passed on " .. (jit and jit.version or _VERSION))
