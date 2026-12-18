-- Verify the previous generation survives corruption and interrupted publication.
local Memoria = require("memoria")
local support = require("tests.support.store")
local open, expect = support.open, support.expect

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

recovery()
interruptions()
