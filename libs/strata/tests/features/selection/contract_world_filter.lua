-- An author can use the same declaration to find a population in a rule
-- or inspect its live members without naming any generated query.
local Strata = require("strata")
local S = Strata.Std
local a = S.Author
local filter = S.Filter
local C = require("tests.contracts.check")
local rules = S.Definitions()
local graph = S.Catalog()

local Player, players = rules:participants("Player", {seats = {3, 1, 2}})
local Permanent = rules:thing("Permanent", {kind = S.ParameterInteger(1, 2)})
local controller = rules:field("controller", "ref", 1)
local hidden = rules:field("hidden", "bool", false)

local function typeOf(name, value)
    return rules:concept(name, {
        extends = Permanent,
        where = function(unit)
            return a.eq(a.get(unit, Permanent.fields.kind.field), value)
        end,
    })
end

local Combatant = typeOf("Combatant", 1)
local Structure = typeOf("Structure", 2)
local Hidden = rules:concept("Hidden", {
    where = function(unit) return a.get(unit, hidden) end,
})
local Controls = rules:relation("Controls", {from = Player, to = Permanent, field = controller})
local Opposing = rules:relation("Opposing", {
    from = Player,
    to = Permanent,
    where = function(player, unit)
        return a.negate(Controls(player, unit))
    end,
})

local Enemy = rules:concept("Enemy", {extends = Permanent, requires = Opposing})
local Visible = rules:concept("Visible", {extends = Enemy, excludes = Hidden})
local Fighters = S.SelectionFilter("Fighters", Enemy, {concept = Combatant})
local Opponents = S.SelectionFilter("Opponents", players, {
    where = function(player, origin) return a.negate(a.eq(player, origin)) end,
})
local Ordered = S.SelectionFilter("Ordered", Opponents, {via = Controls})
local Towers = S.SelectionFilter("TowersOnly", Opposing, {excludes = Combatant})
local Own = S.SelectionFilter("Own", Permanent, {requires = Controls})
local unit = a.arg("unit")

local function piece(id, kind, owner)
    local row = Permanent:instance(id, {kind = kind})
    row.controller = owner
    return row
end

local setup = {
    entities = {
        {id = 1}, {id = 2}, {id = 3},
        piece(4, 1, 2), piece(5, 2, 3), piece(6, 1, 1), piece(7, 1, 2),
    },
    definitions = {
        S.Query("Enemies", "", "list", filter(Enemy)),
        S.Query("Towers", "", "list", filter(Enemy, Structure)),
        S.Query("VisibleFighters", "", "list", filter(Fighters, Visible)),
        S.Query("OpposingUnits", "", "list", filter(Opposing, Combatant)),
        S.Query("Mine", "", "list", filter(Controls)),
        S.Query("OrderedEnemies", "", "list", filter(Ordered, Enemy)),
        S.Query("Structures", "", "list", filter(Towers)),
        S.Query("OwnUnits", "", "list", filter(Own)),
        S.Command("Take", "unit:ref", {
            a.guard(Enemy(unit), "expected enemy"),
            a.set(unit, controller, a.actor()),
        }),
        S.Command("Hide", "unit:ref", {a.set(unit, hidden, true)}),
        S.Command("Leave", "unit:ref", {a.retire(unit)}),
    },
}

rules:declare(graph)
graph:declareAll({Fighters, Ordered, Towers, Own})
local book = graph:compile(S.Compose(setup, rules:library()))
local session = Strata.open(arg[1], book)

local function verify(match, actor, name, expected, ...)
    local before = match:save()
    C.list(name, match:query_items(actor, name), expected)
    C.list(name, match:filter(actor, ...), expected)
    C.unchanged(name, match, before)
end

verify(session, 1, "Enemies", {4, 5, 7}, Enemy)
verify(session, 2, "Enemies", {5, 6}, Enemy)
verify(session, 3, "Enemies", {4, 6, 7}, Enemy)
verify(session, 1, "Towers", {5}, Enemy, Structure)
verify(session, 3, "Towers", {}, Enemy, Structure)
verify(session, 1, "OpposingUnits", {4, 7}, Opposing, Combatant)
verify(session, 2, "Mine", {4, 7}, Controls)
verify(session, 1, "OrderedEnemies", {5, 4, 7}, Ordered, Enemy)
verify(session, 2, "OwnUnits", {4, 7}, Own)
verify(session, 1, "Structures", {5}, Towers)
verify(session, 1, "VisibleFighters", {4, 7}, Fighters, Visible)
C.list("redundant parent", session:filter(1, Enemy, Permanent), {4, 5, 7})
C.list("contradiction", session:filter(1, Combatant, Structure), {})
assert(session:query(1, Towers.matches, {1, 1, 5}) == 1)
assert(session:query(1, Towers.matches, {1, 1, 4}) == 0)

local foreign = S.Symbol("Concept", "Enemy")
C.rejects("foreign declaration", session.filter, session, 3, Towers, foreign)
C.rejects("declared Concept or Relation", filter, "Enemy")
C.rejects("declared Concept or Relation", filter, Enemy, controller)
C.rejects("entry at 1", filter, Enemy, nil)
C.rejects("declared Concept or Relation", rules.concept, rules, "Bad", {requires = controller})
C.rejects("unknown concept field", rules.concept, rules, "Bad", {exclude = Hidden})

assert(session:submit(1, "Hide", {7}))
verify(session, 1, "VisibleFighters", {4}, Fighters, Visible)
assert(session:submit(1, "Take", {4}))
C.command(session, 1, "Take", {4}, "expected enemy")
assert(session:submit(1, "Leave", {5}))

local restored = session:restore(session:save())
for _, match in ipairs({session, restored, restored:replay()}) do
    verify(match, 1, "VisibleFighters", {}, Fighters, Visible)
    verify(match, 1, "Enemies", {7}, Enemy)
    verify(match, 1, "Mine", {4, 6}, Controls)

    local enemy = S.DescribeSymbol(match, Enemy).contract
    assert(enemy.extends == "Permanent" and enemy.requires == "Opposing")
    assert(S.DescribeSymbol(match, Visible).contract.excludes == "Hidden")
end
