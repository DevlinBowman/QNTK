-- One game question can identify live subjects, count them or guard a rule.
-- Repeated events, a changed allegiance and a gap between turns separate the answers.
local Strata = require("strata")
local S = Strata.Std
local C = require("tests.contracts.check")
local a = S.Author
local rules = S.Definitions()
local graph = S.Catalog()
local filter, did = S.Filter, S.Did

local Unit = rules:thing("Unit")
local owner = rules:field("owner", "ref", 1)
local Enemy = rules:concept("Enemy", {
    extends = Unit,
    where = function(unit) return a.negate(a.eq(a.get(unit, owner), a.actor())) end,
})

local Attack = S.Symbol("Fact", "Attack", {subject = "source", identity = "id"})
local Block = S.Symbol("Fact", "Block", {subject = "defender"})
local Open = S.Symbol("Fact", "BeginTurn")
local Close = S.Symbol("Fact", "EndTurn")
local Turn = S.Period(Open, Close)
local attacked = did(Attack, Turn.this)
local idle = S.Without(attacked)
local previous = did(Attack, Turn.previous)
local blocked = did(Block)
local Attackers = S.SelectionFilter("Attackers", Enemy, {requires = attacked})
local source, target = a.arg("source"), a.arg("target")

local function unit(id, player)
    local row = Unit:instance(id, {})
    row.owner = player
    return row
end

local setup = {
    entities = {{id = 1}, {id = 2}, unit(3, 2), unit(4, 2), unit(5, 1)},
    definitions = {
        S.Fact(Open, ""),
        S.Fact(Close, ""),
        S.Fact(Attack, "source:id target:id"),
        S.Fact(Block, "defender:ref"),
        S.Command("Begin", "", {a.emit(Open)}),
        S.Command("End", "", {a.emit(Close)}),
        S.Command("Hit", "source:ref target:ref", {a.emit(Attack, a.id(source), a.id(target))}),
        S.Command("Defend", "target:ref", {a.emit(Block, target)}),
        S.Command("Take", "target:ref", {a.set(target, owner, a.actor())}),
        S.Command("Leave", "target:ref", {a.retire(target)}),
        S.Command("Counter", "", {a.guard(did(Enemy, Attack, Turn.this), "no enemy attack")}),
        S.Query("Did", "", "bool", did(Enemy, Attack, Turn.this)),
        S.Query("Anyone", "", "bool", S.Any(Enemy, attacked)),
        S.Query("Nobody", "", "bool", S.None(Enemy, attacked)),
        S.Query("Everyone", "", "bool", S.All(Enemy, attacked)),
        S.Query("HowMany", "", "int", S.Count(Enemy, attacked)),
        S.Query("Which", "", "list", filter(Enemy, attacked)),
        S.Query("Idle", "", "list", filter(Enemy, idle)),
        S.Query("Before", "", "list", filter(Enemy, previous)),
        S.Query("Both", "", "list", filter(Enemy, attacked, blocked)),
        S.Query("Friendly", "", "list", filter(Unit, S.Without(Enemy))),
        S.Query("AnyIdle", "", "bool", S.Any(filter(Enemy, idle))),
        S.Query("IdleCount", "", "int", S.Count(filter(Enemy, idle))),
    },
}

rules:declare(graph)
graph:declare(Attackers)
local book = graph:compile(S.Compose(setup, rules:library()))
local match = Strata.open(arg[1], book)

local function verify(session, player, active, inactive, earlier)
    local before = session:save()
    local function list(name, expected, condition)
        C.list(name, session:query_items(player, name), expected)
        C.list(name, session:filter(player, Enemy, condition), expected)
    end

    list("Which", active, attacked)
    list("Idle", inactive, idle)
    list("Before", earlier, previous)
    C.list("named selection", session:filter(player, Attackers), active)
    C.equal("did", session:query(player, "Did"), #active > 0 and 1 or 0)
    C.equal("any", session:query(player, "Anyone"), #active > 0 and 1 or 0)
    C.equal("none", session:query(player, "Nobody"), #active == 0 and 1 or 0)
    C.equal("all", session:query(player, "Everyone"), #inactive == 0 and 1 or 0)
    C.equal("count", session:query(player, "HowMany"), #active)
    C.equal("any list", session:query(player, "AnyIdle"), #inactive > 0 and 1 or 0)
    C.equal("count list", session:query(player, "IdleCount"), #inactive)
    C.unchanged("questions", session, before)
end

C.rejects("entry at 1", did, Attack, nil)
C.rejects("entry at 2", did, Enemy, Attack, nil)
C.rejects("expected Did(event, period)", did, Attack, Turn.this, Turn.previous)
C.rejects("missing event subject", did, Open, Turn.this)
C.rejects("expected a history period", did, Attack, Turn)
C.rejects("expected distinct", S.Period, Open, Open)
C.rejects("expected a declared Fact", did, Enemy, Unit, Turn.this)
local altered = did(Attack, Turn.this)
altered.during.first = Close
C.rejects("changed filter condition", filter, Enemy, altered)

assert(match:submit(1, "Hit", {3, 4}))
verify(match, 1, {}, {3, 4}, {})
assert(match:submit(1, "Begin"))
C.command(match, 1, "Counter", {}, "no enemy attack")
assert(match:submit(1, "Hit", {3, 4}))
assert(match:submit(1, "Hit", {3, 4}))
assert(match:submit(1, "Counter"))
verify(match, 1, {3}, {4}, {})
verify(match, 2, {}, {5}, {})

assert(match:submit(1, "Defend", {3}))
C.list("intersection", match:query_items(1, "Both"), {3})
C.list("intersection", match:filter(1, Enemy, attacked, blocked), {3})
C.list("friendly", match:query_items(1, "Friendly"), {5})
assert(match:submit(1, "Take", {3}))
verify(match, 1, {}, {4}, {})
verify(match, 2, {3}, {5}, {})
assert(match:submit(1, "Hit", {4, 5}))
verify(match, 1, {4}, {}, {})

assert(match:submit(1, "End"))
verify(match, 1, {}, {4}, {4})
assert(match:submit(1, "Hit", {5, 4}))
verify(match, 2, {}, {3, 5}, {3})
assert(match:submit(1, "Begin"))
assert(match:submit(2, "Hit", {5, 4}))
local restored = C.recover(match)
for _, session in ipairs({match, restored, restored:replay()}) do
    verify(session, 2, {5}, {3}, {3})

    local contract = S.DescribeSymbol(session, Attackers).contract.requires
    assert(contract.event == Attack.name and contract.during.first == Open.name)
    assert(contract.during.closing == Close.name)

    local links = {}
    for _, edge in ipairs(S.DescribeSymbol(session, Attackers).uses) do
        links[edge.site] = edge.id
    end
    assert(links["requires.event"] == Attack.id)
    assert(links["requires.during.first"] == Open.id)
    assert(links["requires.during.closing"] == Close.id)
end

assert(match:submit(1, "Leave", {4}))
verify(match, 1, {}, {}, {})
