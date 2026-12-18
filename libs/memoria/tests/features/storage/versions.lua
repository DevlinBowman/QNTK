-- Check explicit format changes under the same lock as ordinary writers.
local Memoria = require("memoria")
local support = require("tests.support.store")
local open, expect = support.open, support.expect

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

versions()
