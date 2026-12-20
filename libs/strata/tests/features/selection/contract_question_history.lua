-- Keep the same subject and period when history is nested or compacted.
-- An absent payload must never turn into a trusted negative answer.
local Strata = require("strata")
local S = Strata.Std
local C = require("tests.contracts.check")
local a = S.Author
local group = S.Definitions()
local Player = group:participants("Player", {seats = {1, 2}})
local Score = S.Symbol("Fact", "Score", {subject = "player"})
local Enter = S.Symbol("Fact", "Enter")
local Exit = S.Symbol("Fact", "Exit")
local last = S.HistoryPrevious(Enter, Exit, "opening")
local scored = S.Did(Score, last)

local function build(mode, condition)
    local graph = S.Catalog()
    group:declare(graph)
    local setup = {
        history = {mode = mode},
        entities = {{id = 1}, {id = 2}},
        definitions = {
            S.Fact(Enter, ""),
            S.Fact(Exit, "opening:event"),
            S.Fact(Score, "player:ref"),
            S.Command("Open", "", {}, "event", a.publish(Enter)),
            S.Command("Close", "opening:event", {a.emit(Exit, a.arg("opening"))}),
            S.Command("Point", "", {a.emit(Score, a.actor())}),
            S.Query("Winners", "", "list", S.Filter(Player, condition)),
            S.Query("Total", "", "int", S.Count(Player, condition)),
        },
    }
    local book = graph:compile(S.Compose(setup, group:library()))
    return Strata.open(arg[1], book)
end

local session = build("inspection", scored)
local function verify(expected)
    C.list("rule", session:query_items(1, "Winners"), expected)
    C.list("host", session:filter(1, Player, scored), expected)
    C.equal("players", session:query(1, "Total"), #expected)
end

local outer = assert(session:submit(1, "Open"))
assert(session:submit(1, "Point"))
local inner = assert(session:submit(1, "Open"))
verify({})
assert(session:submit(2, "Point"))
assert(session:submit(1, "Close", {inner}))
verify({2})
assert(session:submit(1, "Close", {outer}))
verify({1, 2})

local foreign = S.Symbol("Fact", "Score", {subject = "player"})
C.rejects("foreign declaration", session.filter, session, 1, Player, S.Did(foreign))

local compact = build("replay", S.Did(Score))
assert(compact:submit(2, "Point"))
assert(compact:submit(2, "Point"))
assert(compact:retention().Score.transient)
for _, match in ipairs({compact, C.recover(compact)}) do
    C.list("compact rule", match:query_items(1, "Winners"), {2})
    C.equal("compact total", match:query(1, "Total"), 1)
    C.rejects("history unavailable", match.filter, match, 1, Player, S.Without(S.Did(Score)))
end
