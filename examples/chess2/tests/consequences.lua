-- Check the links a developer can discover before play against the exact
-- operations and departures that survive a committed move.
local S = require("strata").Std
local C = require("chess")
local open = require("game")

local function declared(session)
    local before = session:save()
    local links = {}
    for _, edge in ipairs(session:consequences(C.Move)) do
        local children = links[edge.owner] or {}
        links[edge.owner] = children
        children[edge.target] = (children[edge.target] or 0) + 1
    end

    assert(S.SymbolsIs(C.Board.departed, "Fact") and S.SymbolsIs(C.Board.moved, "Fact"))
    assert(links[C.Move][C.Apply] and links[C.Move][C.Played])
    assert(links[C.Apply][C.Attack] and links[C.Apply][C.EnPassant])
    assert(links[C.EnPassant][C.Attack] and links[C.Attack][C.Capture])
    assert(links[C.Capture][C.Board.departed] and not links[C.Capture][C.Board.moved])
    assert(links[C.Castle][C.Relocate] == #C.Castle.flanks)
    assert(links[C.Relocate][C.Board.moved] and links[C.Relocate][C.Board.departed])

    assert(table.concat(session:produces(C.Move)) == C.Played.name)
    assert(table.concat(session:produces(C.Capture)) == C.Board.departed.name)
    assert(#session:produces(C.Attack) == 0)
    assert(#session:consequences(C.ClaimDraw) == 0)
    assert(not pcall(session.consequences, session, S.Symbol("Action", C.Move.name)))
    assert(before == session:save())
end

local function departure(session, path, rank)
    local captures = session:events(C.Capture)
    assert(#captures == 1)
    local removed = session:outcomes(captures[1], C.Board.departed)
    assert(#removed == 1)

    local event = removed[1]
    local calls = session:ancestry(event).calls
    assert(#calls == #path)
    for i, program in ipairs(path) do assert(calls[i].program == program) end

    local victim = session:occurrence(captures[1], C.Capture).inputs.unit
    local change = S.InspectMovement(session, C.Board, event)
    assert(change.unit == victim and change.fromY == rank and not change.toX)
    assert(change.action == calls[2].event)
end

local function ordinary(library)
    local king, rook = C.King, C.Rook
    local game = open(library, {armies = {{e1 = king, a1 = rook}, {e8 = king, a4 = rook}}, quiet = 12})
    declared(game:inspect())
    assert(game:Move("a1", "a4") and game:position().quiet == 0)
    assert(game:Move("e8", "f8") and game:position().quiet == 1)

    local live = game:inspect()
    for _, session in ipairs({live, live:restore(live:save()), live:replay()}) do
        declared(session)
        departure(session, {C.Board.departed, C.Capture, C.Attack, C.Apply, C.Move}, 4)
        assert(#session:events(C.Board.departed) == 3)
        assert(#session:events(C.Relocate) == 2)
        assert(session:latest(C.Played).inputs.reset == 0)
    end
end

return function(library)
    ordinary(library)
    local game = open(library)
    assert(game:Move("e2", "e4") and game:Move("a7", "a6"))
    assert(game:Move("e4", "e5") and game:Move("d7", "d5"))
    assert(#game:inspect():events(C.Capture) == 0)
    assert(game:Move("e5", "d6"))

    local path = {C.Board.departed, C.Capture, C.Attack, C.EnPassant, C.Apply, C.Move}
    departure(game:inspect(), path, 5)
end
