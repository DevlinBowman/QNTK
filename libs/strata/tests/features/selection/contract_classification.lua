-- Five references to the same type have distinct purposes. Check the
-- classifications, optional input and action subject through public reads.
local Strata = require("strata")
local S = Strata.Std
local C = require("tests.contracts.check")
local a = S.Author
local rules = S.Definitions()
local graph = S.Catalog()
local Item = rules:thing("Item", {rating = S.ParameterInteger(0, 5)})
local Combatant = rules:concept("Combatant", {
    extends = Item,
    where = function(item) return a.lt(0, a.get(item, Item.fields.rating.field)) end,
})

local Veteran = rules:concept("Veteran", {
    extends = Combatant,
    where = function(item) return a.lt(2, a.get(item, Item.fields.rating.field)) end,
})
local Armed = rules:concept("Armed", {extends = Item, requires = Combatant})
local Unarmed = rules:concept("Unarmed", {extends = Item, excludes = Combatant})
local Bonus = S.Action "Bonus" {
    recipient = S.ParameterOptional(S.ParameterOneOf({Combatant})),
    contract = {},
}
local Train = S.Symbol("Action", "Train")
local pupil = S.Binding("pupil", Combatant)
local train = graph:action(Train, {
    inputs = {pupil},
    apply = {a.set(pupil, Item.fields.rating.field, 5)},
})

local setup = {
    entities = {
        {id = 1},
        Item:instance(2, {rating = 0}),
        Item:instance(3, {rating = 1}),
        Item:instance(4, {rating = 4}),
    },
    definitions = {
        S.Command("Teach", "pupil:ref", {a.invoke(Train, a.arg("pupil"))}),
    },
}

rules:declare(graph)
graph:declare(Bonus.symbol)
local book = graph:compile(S.Compose(setup, rules:library(), train))
local session = Strata.open(arg[1], book)

local function inspect(match)
    local veteran = S.DescribeSymbol(match, Veteran).contract
    local armed = S.DescribeSymbol(match, Armed).contract
    local unarmed = S.DescribeSymbol(match, Unarmed).contract
    assert(veteran.extends == "Combatant")
    assert(armed.extends == "Item" and armed.requires == "Combatant")
    assert(unarmed.extends == "Item" and unarmed.excludes == "Combatant")

    local recipient = S.DescribeSymbol(match, Bonus.symbol).contract.interface.inputs.recipient
    assert(recipient.optional and recipient.choices[1] == "Combatant")
    assert(S.DescribeSymbol(match, Train).bindings.pupil.type == Combatant.id)

    local links = {}
    for _, edge in ipairs(S.SymbolsUsedBy(match, Combatant)) do
        links[edge.id .. "/" .. edge.site] = true
    end

    assert(links[Veteran.id .. "/extends"] and links[Armed.id .. "/requires"])
    assert(links[Unarmed.id .. "/excludes"] and links[Train.id .. "/bindings.pupil"])
    assert(links[Bonus.symbol.id .. "/interface.inputs.recipient.choices.1"])
end

assert(Bonus({}).recipient == nil)
assert(Bonus({recipient = Combatant}).recipient == Combatant)
C.rejects("declared alternative", Bonus, {recipient = Item})
C.list("subtype", session:filter(1, Veteran), {4})
C.list("requirement", session:filter(1, Armed), {3, 4})
C.list("exclusion", session:filter(1, Unarmed), {2})
inspect(session)

assert(not session:submit(1, "Teach", {2}))
assert(session:submit(1, "Teach", {3}))
local restored = session:restore(session:save())
for _, match in ipairs({session, restored, restored:replay()}) do
    C.list("changed subtype", match:filter(1, Veteran), {3, 4})
    inspect(match)
end
