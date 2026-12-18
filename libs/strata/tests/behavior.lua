-- Verify the published gameplay history against external rules, including failures after nested work.
local Session = require("lua.strata")
local a = require("lua.author")
local encounter = dofile("../../examples/strata/encounter/game.lua")
local function setup()
    return encounter({
        {id = 1}, {id = 2, guarded = true, guardian = 3}, {id = 3, hp = 5, prevention = 2},
    })
end

local function find(session, kind, name, revision)
    for n = 1, session:size() do
        local e = session:entry(n)
        if e.kind == kind and e.name == name and e.revision == revision then return e end
    end
end

local function compare(left, right)
    assert(left:size() == right:size())
    for i = 1, left:size() do
        local a, b = left:entry(i), right:entry(i)
        for k, v in pairs(a) do
            if k == "args" then assert(table.concat(v, ",") == table.concat(b.args, ","))
            else assert(v == b[k], k) end
        end
    end
end

local function play()
    local s = Session.open(arg[1], setup())
    local branch = s:fork()
    assert(branch:submit(1, "Damage", {2, 6}) == 4)
    assert(s:size() == 0 and s:get(3, "hp") == 5)
    assert(s:submit(1, "Damage", {2, 6}) == 4)
    compare(s, branch)
    local start, done = find(s, "begin", "Damage", 1), find(s, "finish", "Damage", 1)
    assert(start.args[1] == 2 and start.args[2] == 6)
    assert(done.args[1] == 3 and done.args[2] == 4 and done.parent == start.position)
    local loss, reaction = find(s, "fact", "HPLost", 1), find(s, "begin", "Accumulate", 1)
    assert(s:entry(reaction.parent).parent == loss.position)
    assert(s:get(3, "lost", loss.position) == 0 and s:get(3, "lost") == 4)
    assert(s:submit(1, "Echo", {}) == 2)
    local link = find(s, "recall", "Damage", 2)
    assert(link.reference == done.position and link.member == "target" and link.after == 3)
    assert(s:get(3, "hp", done.position) == 1 and s:get(3, "hp") == 0)
    assert(s:get(2, "hp") == 10 and s:get(3, "lost") == 5)
    assert(find(s, "fact", "HPLost", 2).args[2] == 1)
    assert(find(s, "fact", "DamageDealt", 2).args[2] == 2)
    assert(branch:get(3, "hp") == 1)
    return s
end

local function denied()
    local s = Session.open(arg[1], setup())
    assert(not s:submit(1, "Echo", {}))
    assert(not s:submit(1, "Damage", {2, -1}))
    assert(not s:submit(1, "Damage", {9, 2}))
    assert(not s:submit(1, "Accumulate", {2, 8}))
    assert(not s:submit(1, "HPLost", {2, 8}))
    assert(s:revision() == 0 and s:size() == 0)
    assert(s:submit(1, "Damage", {2, 1}) == 0)
    assert(find(s, "fact", "DamageDealt", 1).args[2] == 0)
    assert(not find(s, "fact", "HPLost", 1))
end

local function rollback()
    local spec = setup()
    table.insert(spec.rules, {phase = "after", on = "Damage", name = "Limit", body = {
        a.guard(a.lt(a.arg("amount"), 4), "over limit"),
    }})
    local s = Session.open(arg[1], spec)
    local result, why = s:submit(1, "Damage", {2, 6})
    assert(not result and why == "over limit")
    assert(s:size() == 0 and s:get(3, "hp") == 5 and s:get(3, "lost") == 0)
    assert(not s:submit(1, "Echo", {}))
    assert(s:submit(1, "Damage", {2, 5}) == 3)
    local before = s:fork()
    assert(not s:submit(1, "Damage", {2, 8}))
    compare(s, before)
    assert(s:get(3, "hp") == 2 and s:get(3, "lost") == 3)
    assert(s:submit(1, "Echo", {}) == 1)
end

compare(play(), play())
denied()
rollback()
