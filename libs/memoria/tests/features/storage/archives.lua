-- Exercise backup validation and restore without displacing a good snapshot.
local Memoria = require("memoria")
local support = require("tests.support.store")
local open, expect = support.open, support.expect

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

archives()
