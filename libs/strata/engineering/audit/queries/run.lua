-- Verify that a single declared classification survives lookup, a change of
-- perspective, a transfer of control, retirement and reconstruction.
local Strata = require("strata")
local S = Strata.Std
local build = assert(loadfile("engineering/audit/queries/world.lua"))
local library = assert(arg[1], "expected native library path")
local book, q = build()
local session = Strata.open(library, book)

local function submit(name, ...)
    assert(session:submit(1, name, {...}))
end

local function list(match, viewer, selector, expected)
    local ids = match:filter(viewer, selector)
    local actual = table.concat(ids, ",")
    assert(actual == expected, selector.name .. " expected [" .. expected .. "] got [" .. actual .. "]")

    local seen = {}
    for _, id in ipairs(ids) do
        assert(not seen[id], "duplicate instance")
        seen[id] = true
    end

    for _, id in ipairs(match:entities()) do
        local member = match:query(viewer, selector.matches, {viewer, viewer, id})
        assert(member == (seen[id] and 1 or 0), selector.name .. " disagrees for " .. id)
    end
end

local function link(match, symbol, site)
    for _, edge in ipairs(S.DescribeSymbol(match, symbol).uses) do
        if edge.site == site then return edge.id end
    end

    error("missing " .. symbol .. " link at " .. site)
end

-- The same dependency can appear in a positive or a negative predicate.
-- Only an explicit refinement here states the resulting subtype.
local function predicateCase(predicate, expected)
    local spec, selectors = build({predicate = predicate})
    local match = Strata.open(library, spec)
    local enemy = selectors.enemy
    local contract = S.DescribeSymbol(match, enemy).contract
    assert(contract.where == true and contract.concept == nil)
    assert(contract.result == "Permanent")

    local calls = {}
    for _, edge in ipairs(S.DescribeSymbol(match, enemy.items).uses) do
        if edge.site == "call" then table.insert(calls, edge.id) end
    end

    list(match, 1, enemy, expected)
    return table.concat(calls, ",")
end

local function lineage(match)
    local role = link(match, q.attackers.id, "from")
    local typeId = link(match, role, "concept")
    assert(link(match, typeId, "extends") == "Concept.Permanent")

    local pool = link(match, role, "from")
    local players = link(match, pool, "from")
    assert(link(match, players, "relation") == "Relation.Opponent")

    local members = link(match, pool, "via")
    assert(link(match, members, "lookup") == "Field.controller")
    assert(link(match, "Relation.Controls", "members") == members)

    local fact = link(match, q.attackers.id, "requires.event")
    assert(S.DescribeSymbol(match, fact).contract.subject == "source")
    assert(link(match, q.attackers.id, "requires.during.first") == "Fact.BeginTurn")

    local contract = S.DescribeSymbol(match, q.hostile).contract
    assert(contract.record.where == true)
    assert(link(match, q.hostile.items.id, "at") == "Field.controller")

    local model = match:record("ThingInstance", "4")
    assert(model.key == "fighter" and model.concept == "Concept.Permanent")
    assert(match:record("ThingInstance", "6").key == model.key)
    assert(match:record(model.collection, model.key).kind == 1)
end

local function check(match, now, thenLive, occurrences)
    local before = match:save()
    list(match, 1, q.attackers, now)
    assert(table.concat(match:query_items(1, "Attackers"), ",") == now)
    list(match, 1, q.hostile, thenLive)
    assert(match:query(1, "Did", {}) == (now == "" and 0 or 1))
    assert(match:query(1, "HostileCount", {}) == occurrences)
    assert(match:save() == before, "query changed checkpoint")
end

local function recover(now, thenLive, occurrences)
    local restored = session:restore(session:save())
    for _, match in ipairs({restored, restored:replay()}) do
        lineage(match)
        check(match, now, thenLive, occurrences)
    end
end

local function positive(test)
    return test
end

local included = predicateCase(positive, "4,6")
local excluded = predicateCase(S.Author.negate, "5")
assert(included:find("Concept.Combatant", 1, true) and included == excluded)
assert(S.DescribeSymbol(session, q.enemy).contract.result == "Combatant")

lineage(session)
list(session, 1, q.opposing, "4,5,6")
list(session, 1, q.structures, "5")
list(session, 1, q.enemy, "4,6")
list(session, 1, q.redundant, "4,6")
list(session, 2, q.enemy, "7,6")
assert(table.concat(session:query_items(1, "FromPlayer", {2}), ",") == "4")
assert(table.concat(session:query_items(1, "FromPlayer", {3}), ",") == "6")
assert(#session:query_items(1, "FromPlayer", {1}) == 0)

submit("Hit", 6, 4)
check(session, "", "", 0)
submit("Begin")
check(session, "", "", 0)

local before = session:save()
local accepted, reason = session:submit(1, "Hit", {5, 4})
assert(not accepted and reason == "expected combatant")
assert(session:save() == before)

-- The publisher is 1, both 4 and 6 are enemies, and only 4 attacked.
submit("Hit", 4, 6)
submit("Hit", 4, 6)
check(session, "4", "4", 2)
list(session, 2, q.attackers, "")

local changed = session:fork()
assert(changed:submit(1, "Transform", {4}))
list(changed, 1, q.structures, "4,5")
check(changed, "", "", 2)

submit("Give", 4, 1)
check(session, "", "4", 2)
submit("Hit", 7, 6)
submit("Give", 7, 2)
check(session, "7", "4", 2)
recover("7", "4", 2)

submit("Leave", 4)
check(session, "7", "", 2)
recover("7", "", 2)

submit("End")
check(session, "7", "", 2)
submit("Begin")
check(session, "", "", 0)
print("Verified classification, source, time, control, retirement, restore and replay.")
