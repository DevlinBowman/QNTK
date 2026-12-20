-- Exercise classification and event lookup through the standalone public API.
-- Vary the meaning of Enemy independently of how an attack is executed.
local options = ... or {}
local S = require("strata").Std
local a = S.Author
local rules = S.Definitions()
local graph = S.Catalog()
local filter = S.SelectionFilter

local player, players = rules:participants("Player", {seats = {1, 2, 3}})
local controller = rules:field("controller", "ref", 1)
local fighter, tower = 1, 2
local permanent = rules:thing("Permanent", {kind = S.ParameterInteger(fighter, tower)})
permanent:load({fighter = {kind = fighter}, tower = {kind = tower}})
local kind = permanent.fields.kind.field

local function subtype(name, code)
    return rules:concept(name, {
        extends = permanent,
        where = function(item)
            return a.eq(a.get(item, kind), code)
        end,
    })
end

local combatant = subtype("Combatant", fighter)
local structure = subtype("Structure", tower)
local controls = rules:relation("Controls", {from = player, to = permanent, field = controller})
local opponent = rules:relation("Opponent", {
    from = player,
    to = player,
    where = function(viewer, other)
        return a.negate(a.eq(viewer, other))
    end,
})

local opponents = filter("Opponents", players, {relation = opponent})
local opposing = filter("OpposingPermanents", opponents, {via = controls})

local enemyType = options.includeStructures and permanent or combatant
local restriction = {concept = enemyType}
if options.predicate then
    local function where(subject)
        return options.predicate(enemyType(subject))
    end

    restriction = {where = where}
end

local enemy = filter("Enemy", opposing, restriction)
local structures = filter("EnemyStructures", opposing, {concept = structure})
local redundant = filter("EnemyPermanent", enemy, {concept = permanent})

local attack = S.Symbol("Fact", "Attack", {subject = "source", identity = "id"})
local opening = S.Symbol("Fact", "BeginTurn")
local turn = S.HistoryCurrent(opening)
local attacked = S.Did(attack, turn)
local attackers = filter("EnemyAttackers", enemy, {requires = attacked})

local viewer = a.actor()
local selected = a.arg("player")
local item = a.var("item")
local fromPlayer = a.filter(S.Filter(enemy), "item", controls(selected, item))
local did = S.Did(enemy, attack, turn)

-- Only control is historical here. The outer concept still tests live kind.
local function wasEnemy(row, unit, origin)
    return opponent(origin, row:at(unit, controller))
end

local hostile = filter("CurrentCombatantsHostileAtAttack", combatant, {
    record = {event = attack, during = turn, where = wasEnemy},
})

-- A journal-first question can still see a departed source. Hit guarantees
-- combatant membership at publication, and the player roster is fixed.
local occurrences = S.HistoryQuery("HostileCount", "", {
    event = attack,
    during = turn,
    reduce = "count",
    where = function(row)
        return wasEnemy(row, row:field(attack.subject), viewer)
    end,
})

local function piece(id, model, playerId)
    local entity = permanent:instance(id, model)
    entity[controller.name] = playerId
    return entity
end

local unit = a.arg("unit")
local target = a.arg("target")
local params = "unit:ref target:ref"
local hit = {
    a.guard(combatant(unit), "expected combatant"),
    a.emit(attack, a.id(unit), a.id(target)),
}

local strike = hit
if options.delegate then
    strike = {a.invoke("Strike", unit, target)}
end

local setup = {
    entities = {
        {id = 1}, {id = 2}, {id = 3},
        piece(4, "fighter", 2),
        piece(5, "tower", 2),
        piece(6, "fighter", 3),
        piece(7, "fighter", 1),
    },
    definitions = {
        S.Query("FromPlayer", "player:ref", "list", fromPlayer),
        S.Query("Did", "", "bool", did),
        S.Query("Attackers", "", "list", S.Filter(enemy, attacked)),
        S.Fact(attack, "source:id target:id"),
        occurrences,
        S.Fact(opening, ""),
        S.Fact("EndTurn", ""),
        S.Command("Begin", "", {a.emit(opening)}),
        S.Command("End", "", {a.emit("EndTurn")}),
        S.Command("Hit", params, strike),
        S.Command("DoubleHit", params, {a.times(2, strike)}),
        S.Command("Mark", "unit:ref", {
            a.guard(S.SelectionCandidates(attackers, viewer, viewer, unit), "expected enemy attacker"),
            a.emit("Marked", unit),
        }),
        S.Fact("Marked", "unit:ref"),
        S.Command("Give", "unit:ref player:ref", {a.set(unit, controller, selected)}),
        S.Command("Transform", "unit:ref", {a.set(unit, kind, tower)}),
        S.Command("Leave", "unit:ref", {a.retire(unit)}),
    },
}

if options.delegate then
    table.insert(setup.definitions, S.Procedure("Strike", params, hit))
end

local queries = {
    attack = attack,
    opposing = opposing, enemy = enemy, structures = structures,
    redundant = redundant, attackers = attackers, hostile = hostile,
}

rules:declare(graph)
graph:declareAll(queries)

return graph:compile(S.Compose(setup, rules:library())), queries
