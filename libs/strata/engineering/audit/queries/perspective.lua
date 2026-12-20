-- Separate a change to the rules from a change to execution packaging.
-- Compare the same attacks through rules, player views and trusted inspection.
local Strata = require("strata")
local Player = require("lua.player")
local bind = require("lua.viewer")
local S = Strata.Std
local build = assert(loadfile("engineering/audit/queries/world.lua"))
local library = assert(arg[1], "expected native library path")

-- This game's observers have different rights to the same attacks.
local function describe(entry, viewer)
    if viewer == 3 then return end

    local row = {source = entry.inputs.source}
    if viewer == 1 then row.target = entry.inputs.target end

    return row
end

local function publish(row, ref)
    row.source = ref(row.source)
    if row.target then row.target = ref(row.target) end
end

local function history(session, event, viewer)
    local attacks = S.ViewFacts("attacks", event, describe, publish):withReceipts()
    local surface = {fields = {attacks}, disclosure = "legal"}
    local page = assert(Player.read(bind(session, viewer, surface)))
    return page.state.view.attacks
end

local function checkHistory(session, event)
    local before = session:save()
    local events = session:events(event)
    assert(#events == 2 and events[1] ~= events[2])
    assert(#session:events("DoubleHit") == 1)

    for _, id in ipairs(events) do
        local attack = session:occurrence(id)
        assert(attack.inputs.source == 4 and attack.inputs.target == 6)
        local raw = session:entry(session:position(id))
        assert(raw.kind == "fact" and raw.name == event.name)
    end

    local full = history(session, event, 1)
    local partial = history(session, event, 2)
    assert(#full == 2 and #partial == 2)
    assert(#history(session, event, 3) == 0)
    assert(full[1].source == full[2].source and full[1].source ~= partial[1].source)
    assert(full[1].evidence.occurrence ~= full[2].evidence.occurrence)

    for index, row in ipairs(full) do
        assert(type(row.source) == "string" and type(row.target) == "string")
        assert(row.source ~= row.target and not row.inputs and not row.parent)
        assert(type(partial[index].source) == "string" and partial[index].target == nil)
    end

    assert(session:save() == before)
end

local function checkWorld(session, q, eligible, refusal)
    local ids = session:filter(1, q.attackers)
    assert(table.concat(ids, ",") == (eligible and "4" or ""))
    assert(session:query(1, "Did", {}) == (eligible and 1 or 0))

    local branch = session:fork()
    local before = branch:save()
    local accepted, reason = branch:submit(1, "Mark", {4})
    if eligible then
        assert(accepted and #branch:events("Marked") == 1)
    else
        assert(not accepted and reason == (refusal or "expected enemy attacker"))
        assert(branch:save() == before)
    end
end

local function play(broad, delegate)
    local book, q = build({includeStructures = broad, delegate = delegate})
    local session = Strata.open(library, book)
    local event = q.attack
    assert(session:submit(1, "Begin", {}))

    local start = session:size()
    assert(session:submit(1, "DoubleHit", {4, 6}))
    local entries = session:size() - start
    checkWorld(session, q, true)
    checkHistory(session, event)

    assert(session:submit(1, "Transform", {4}))
    local restored = session:restore(session:save())
    for _, match in ipairs({session, restored, restored:replay()}) do
        checkWorld(match, q, broad)
        checkHistory(match, event)
    end

    assert(session:submit(1, "Give", {4, 1}))
    checkWorld(session, q, false)
    assert(session:submit(1, "Leave", {4}))
    checkWorld(session, q, false, "unknown entity 4")
    checkHistory(session, event)
    return entries
end

for _, broad in ipairs({false, true}) do
    local direct = play(broad, false)
    local delegated = play(broad, true)
    assert(direct ~= delegated, "expected different execution traces")
    print(("One command, two attacks, one attacker. Journal entries %d and %d."):format(direct, delegated))
end
