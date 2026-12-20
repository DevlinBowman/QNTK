-- Check a historical prerequisite at resolution and measure just the two
-- intended losses per original leader, even across a suspended choice.
local Strata = require("strata")
local build = require("tests.support.outcomes.round_drain")
local C = require("tests.contracts.check")

local function play(match, command, player)
    assert(match:submit(player or 1, command))
end

local function begin(life, shields, sideEffect)
    local match = Strata.open(arg[1], build(life, shields, sideEffect))
    play(match, "Begin")
    return match
end

local function life(match, expected)
    for player, total in ipairs(expected) do
        C.equal("life of player " .. player, match:get(player, "Life"), total)
    end
end

local function choose(match, options, player)
    local prompt = assert(match:pending(1))
    C.equal("chooser", match:pending_actor(), 1)
    C.list("another opponent", prompt.choices, options)
    assert(match:answer(1, prompt, player))
end

local function finished(match, count)
    assert(not match:pending_actor())
    C.equal("following instruction", #match:events("Continued"), count)
    C.recover(match)
end

local function everyoneAttacks(match)
    for player = 2, 4 do play(match, "Strike", player) end
end

-- A false prerequisite skips the clause. A later attack never resumes it.
-- The caster and a second attack by the same opponent cannot stand in for 4.
local initial = {10, 20, 15, 12}
local missed = begin(initial)
for _, id in ipairs({1, 2, 2, 3}) do play(missed, "Strike", id) end
play(missed, "Play")
play(missed, "Resolve")
finished(missed, 1)
play(missed, "Strike", 4)
finished(missed, 1)
life(missed, initial)
assert(#missed:events("Drain") == 0 and #missed:events("GainLife") == 0)

-- The previous round was complete when queued, but has ended by resolution.
play(missed, "Play")
play(missed, "End")
play(missed, "Begin")
play(missed, "Resolve")
finished(missed, 2)
life(missed, initial)

-- The last attack occurs after queuing. Player 4 advances the queue, but
-- player 1 still owns the choice, the perspective and the eventual gain.
local shielded = begin(initial, {[3] = 1})
play(shielded, "Strike", 2)
play(shielded, "Strike", 3)
play(shielded, "Play")
play(shielded, "Strike", 4)
life(shielded, initial)
assert(not shielded:pending_actor() and #shielded:events("Drain") == 0)
play(shielded, "Resolve", 4)
local question = assert(shielded:pending(1))
local before = shielded:save()
assert(not shielded:answer(1, question, 2))
C.unchanged("cannot choose the leader", shielded, before)
choose(shielded, {3, 4}, 3)
life(shielded, {14, 17, 14, 12})
finished(shielded, 1)

-- Both leaders qualify before either loses life. Choosing the other tied
-- leader first puts them below player 4, yet they still get their turn.
local tied = begin({40, 20, 20, 19})
everyoneAttacks(tied)
play(tied, "Play")
play(tied, "Resolve")
choose(tied, {3, 4}, 3)
life(tied, {40, 17, 18, 19})
assert(#tied:events("GainLife") == 0)
tied = C.recover(tied)
choose(tied, {2, 4}, 2)
life(tied, {50, 15, 15, 19})
C.equal("one combined gain", #tied:events("GainLife"), 1)
finished(tied, 1)

-- A separate action causes the same event during resolution. Only the
-- original action's own outcomes contribute, including on a second cast.
local nested = begin(initial, nil, true)
everyoneAttacks(nested)
for cast = 1, 2 do
    play(nested, "Play")
    play(nested, "Resolve")
    choose(nested, {3, 4}, 3)
    local drain = nested:events("Drain")[cast]
    local losses = nested:outcomes(drain, "LifeLost")
    C.equal("all loss occurrences", #nested:events("LifeLost"), 3 * cast)
    C.equal("losses this way", #losses, 2)
    C.equal("leader loss", nested:inputsAt(losses[1]).amount, 3)
    C.equal("second loss", nested:inputsAt(losses[2]).amount, 2)
    life(nested, {10 + 5 * cast, 20 - 3 * cast, 15 - 2 * cast, 12 - cast})
    finished(nested, cast)
end

-- Life has a zero floor in this game. Full prevention and an inability
-- to lose the full amount both reduce the gain.
local limited = begin({10, 8, 1, 5}, {[2] = 3})
everyoneAttacks(limited)
play(limited, "Play")
play(limited, "Resolve")
choose(limited, {3, 4}, 3)
life(limited, {11, 8, 0, 5})
C.equal("positive losses only", #limited:events("LifeLost"), 1)
finished(limited, 1)
