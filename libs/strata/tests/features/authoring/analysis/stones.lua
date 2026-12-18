-- Check every legal line of the handbook game against the printed rules, including terminal positions.
local Session = require("lua.strata")
local game = dofile("../../examples/strata/stones/game.lua")

local function refused(s, player, amount, reason)
    local before = s:save()
    local verdict = s:probe(player, {{command="Take", args={amount}}})[1]
    assert(verdict.status == "blocked" and verdict.reason == reason)
    local result, why = s:submit(player, "Take", {amount})
    assert(result == nil and why == reason)
    assert(s:diagnostic().code == "rule.refused" and s:save() == before)
end

local function complete(s, winner)
    assert(s:query(1, "Finished", {}) == 1)
    assert(s:query(winner, "Won", {}) == 1 and s:query(3-winner, "Won", {}) == 0)
    for player = 1, 2 do refused(s, player, 1, "game over") end
    assert(s:replay():save() == s:save())
    return 1
end

local function afterTake(s, player, amount, left)
    local child = s:fork()
    local before = child:save()
    local checks = child:probe(player, {{command="Take", args={amount}}})
    assert(checks[1].status == "allowed" and child:save() == before)
    assert(child:submit(player, "Take", {amount}, checks.revision) == left)
    local events = child:events("Taken")
    assert(#events == child:revision())
    local row = child:entry(child:position(events[#events]))
    assert(row.args[1] == player and row.args[2] == amount and row.args[3] == left)
    return child
end

local function explore(s, player, pile, limit)
    assert(s:query(player, "Remaining", {}) == pile)
    if pile == 0 then return complete(s, 3-player) end
    assert(s:query(player, "Finished", {}) == 0)
    for seat = 1, 2 do assert(s:query(seat, "Won", {}) == 0) end
    refused(s, 3-player, 1, "wrong turn")
    refused(s, player, -1, "take at least one")
    refused(s, player, 0, "take at least one")
    refused(s, player, limit+1, "over limit")
    if pile < limit then refused(s, player, pile+1, "too few stones") end
    local lines = 0
    for amount = 1, math.min(limit, pile) do
        local child = afterTake(s, player, amount, pile-amount)
        lines = lines + explore(child, 3-player, pile-amount, limit)
    end
    return lines
end

local function play(pile, limit)
    local s = Session.open(arg[1], game{pile=pile, limit=limit})
    return explore(s, 1, pile, limit)
end

assert(play(5, 2) == 8)
assert(play(4, 3) == 7)
assert(not pcall(game, {pile=0, limit=1}))
assert(not pcall(game, {pile=1, limit=0}))
assert(not pcall(game, {pile=1, limit=1.5}))
