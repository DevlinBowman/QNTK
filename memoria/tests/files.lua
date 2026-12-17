-- Run each phase in a fresh process. The interrupted writer exits with
-- the record lock held and a partial staging file still on disk.
local Memoria = require("memoria")
local directory, phase = assert(arg[1]), assert(arg[2])
local function open() return Memoria.open { location = directory, format = "edition-1" } end
local store = open()

if phase == "initial" then
    assert(store:save("match", "accepted").generation == 1)
    assert(store:save_from("match", function(write)
        local value, issue = open():load("match")
        assert(not value and issue.code == "busy", tostring(issue))
        return write("next")
    end).generation == 2)
elseif phase == "interrupt" then
    assert(store:load("match") == "next")
    store:save_from("match", function(write)
        assert(write(string.rep("incomplete", 8192)))
        os.exit(23)
    end)
    error("Expected writer interruption")
elseif phase == "resume" then
    local data, info = store:load("match")
    assert(data == "next" and info.generation == 2)
    local second = open()
    assert(second:load("match") == "next")
    assert(store:save("match", "third").generation == 3)
    local stale, conflict = second:save("match", "old")
    assert(not stale and conflict.code == "stale")
    local file = assert(io.open(directory .. "/match.a", "wb"))
    assert(file:write("damaged"))
    assert(file:close())
    local recovered, status = second:load("match")
    assert(recovered == "next" and status.degraded)
    assert(second:save("match", "repaired"))
    assert(open():load("match") == "repaired")
    print("Disk restart, process interruption, locking, recovery and repair passed")
else
    error("unknown phase")
end
