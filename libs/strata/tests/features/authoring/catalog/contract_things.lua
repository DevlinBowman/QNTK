-- Thing declarations belong to one game and can refer to one another.
-- Only the initial state supplies runtime instances.
local S = require("lua.standard")
local game = S.Catalog()
local Product
Product = S.Thing(game,"Product") {
    size = S.ParameterInteger(1,10),
    contains = S.ParameterOptional(function(value,path) return Product.check(value,path) end),
}

local function bind(_,fields,resolve)
    if fields.contains then fields.contains = resolve(fields.contains) end
    return fields
end

local function rejected(data,message)
    local ok,err = pcall(function() Product:defineAll(data,bind) end)
    assert(not ok and tostring(err):find(message,1,true),tostring(err))
    assert(not game.Box and not game.Crate)
end
rejected({Box={size=2},Crate={size=4,typo=true}},"unknown parameter")
rejected({Box={size=2,contains="Crate"}},"references unknown Crate")
rejected({Box={size=2,contains="Box"}},"circular definition")
rejected({compile={size=2}},"duplicate game name")

local data = {Crate={size=4},Box={size=2,contains="Crate"}}
Product:defineAll(data,bind)
assert(game.Box.classification=="Thing" and game.Box.kind=="Concept")
assert(Product:items()[1]==game.Box and Product:code(game.Crate)==2)
assert(game.Box.contains==game.Crate and data.Box.contains=="Crate")
local original = game.Crate
data.Crate.size = 9
Product:variant(function(name,fields)
    if name=="Box" then fields.size = 3 end
end)
assert(game.Box.size==3 and game.Box.contains==game.Crate and game.Crate.size==4)
assert(not pcall(function() Product:code(original) end))

local book = game:compile{entities={{id=1}}}
local session = require("lua.strata").open(arg[1],book)
assert(#session:entities()==1)
assert(S.DescribeSymbol(session,game.Box.id) and S.DescribeSymbol(session,game.Crate.id))
assert(not pcall(function() Product:variant(function() end) end))
local other = S.Catalog()
S.Thing(other,"Product") {}:defineAll{Box={}}
assert(not pcall(function() Product:code(other.Box) end))
local restored = session:restore(session:save())
assert(#restored:entities()==1 and S.DescribeSymbol(restored,game.Crate.id))

-- A Thing family can serve as the zone's executable member concept without
-- a second symbol, even when a separate participant roster owns the zone.
local function membership()
    local catalog, group = S.Catalog(), S.Definitions()
    local keeper = group:participants("Keeper", {seats = {1}, list = "Roster"})
    local item = S.Thing(catalog, "Item") {}
    local marked = group:field("marked", "bool", false)
    local predicate = function(subject) return S.Author.get(subject, marked) end
    assert(not pcall(group.concept, group, item.symbol, {where = predicate, extends = keeper}))
    assert(group:concept(item.symbol, {where = predicate}) == item.symbol)

    local shelf = group:zone("Shelf", {owner = keeper, accepts = item.symbol})
    group:declare(catalog)
    local setup = {entities = {{id = 1}, {id = 2, marked = true}, {id = 3}}}
    local spec = catalog:compile(S.Compose(setup, group:library()))
    local origins = S.Symbols.origins(spec)
    assert(origins[item.symbol.id].family == "Thing")
    assert(origins[keeper.id].family == "Participants")
    assert(origins[keeper.id].programs[1] == "Roster")
    assert(origins[keeper.id].outputs.members.name == "Roster")
    local zone = origins[shelf.id]
    assert(zone.provider.scope == "Collections" and zone.provider.name == "DefineZone")
    assert(zone.outputs.add.id == shelf.add.id and zone.outputs.add.execution == "procedure")
    assert(zone.outputs.members.result == "list" and zone.outputs.contains.result == "bool")
    assert(zone.outputs.entered.execution == "fact" and zone.outputs.entered.name == shelf.entered)
    zone.outputs.add.name = "other"
    assert(S.SymbolsOrigins(spec)[shelf.id].outputs.add.name == shelf.add.name)

    local match = require("lua.strata").open(arg[1], spec)
    assert(S.DescribeSymbol(match, shelf).contract.accepts == item.symbol.name)
    assert(match:query(1, "Shelf.add.allowed", {1, 2}) == 1)
    assert(match:query(1, "Shelf.add.allowed", {1, 3}) == 0)
    assert(match:query(1, "Shelf.add.allowed", {3, 2}) == 0)
end

membership()

-- A standard Thing keeps its identity even when its display name differs.
local function properties()
    local group, graph = S.Definitions(), S.Catalog()
    local P = S.Parameter
    local item = group:defineAll({
        tool = S.Concept(S.Thing) {
            name = P.text,
            type = P.text,
            uses = P.optional(P.integer()),
            activate = P.optional(P.action),
        },
    }).tool
    local function instance(id, attrs)
        return group:instance(item, id, attrs)
    end

    assert(not pcall(instance, 1, {name = "Lamp"}))
    assert(not pcall(instance, 1, {type = "Light"}))
    assert(not pcall(instance, 1, {name = "Lamp", type = "Light", uses = 1.5}))
    assert(not pcall(instance, 1, {name = "Lamp", type = "Light", activate = "Shine"}))
    assert(not pcall(instance, 1, {name = "Lamp", type = "Light", typo = 0}))

    local shine = S.Symbol("Action", "Shine")
    local function build(action)
        local first = instance(1, {name = "Lamp", type = "Light", uses = 0, activate = action})
        local second = instance(2, {name = "Mirror", type = "Light"})
        local setup = {entities = {first, second}, definitions = {S.Ability(shine, "", {})}}
        return graph:compile(S.Compose(setup, group:library()))
    end

    group:declare(graph)
    assert(not pcall(build, S.Symbol("Action", "Shine")))
    assert(not pcall(build, S.Symbol("Action", "Missing")))
    local spec = build(shine)
    local match = require("lua.strata").open(arg[1], spec)
    local uses = item.fields.uses
    for _, current in ipairs({match, match:restore(match:save()):replay()}) do
        local lamp = current:record(item.id, "1")
        assert(lamp.name == "Lamp" and lamp.type == "Light" and lamp.activate == shine.id)
        assert(current:record(item.id, "2").activate == nil)
        assert(current:at(nil, 1, uses.field) == 0 and current:at(nil, 1, uses.present) == 1)
        assert(current:at(nil, 2, uses.present) == 0)
        assert(S.DescribeSymbol(current, item).contract.fields.uses.optional)
        assert(S.Symbols.usedBy(current, shine)[1].id == item.id)
    end
end

properties()

-- One checked row can supply multiple live objects without becoming a Concept.
local function loadedModels()
    local group, graph = S.Definitions(), S.Catalog()
    local P, a = S.Parameter, S.Author
    local thing = S.Concept(S.Thing) {name = P.text, uses = P.optional(P.integer())}
    assert(thing:check({name = "Lamp"}).uses == nil)
    local tool = group:defineAll({tool = thing}).tool
    local row = {name = "Lamp", uses = 3}
    assert(tool:check(row).uses == 3 and #tool:keys() == 0)
    local ok, why = pcall(tool.load, tool, {lamp = row, other = {name = "Light", uses = false}})
    assert(not ok and why:find("Concept.tool[other].uses", 1, true))
    assert(#tool:keys() == 0)
    tool:load({lamp = row, spare = {name = "Spare"}})
    assert(#group:creation():finish() == 0)
    tool:create("lamp")
    row.uses = 99
    tool:model("lamp").uses = 77
    assert(tool:model("lamp").uses == 3)
    assert(not pcall(tool.load, tool, {other = row}))
    group:declare(graph)

    local catalog, create = group:creation()
    assert(not pcall(create, tool, "missing"))
    local first = catalog.entities[1]
    local second = create(tool, "lamp")
    assert(first.id == 1 and second.id == 2)
    local uses = tool.fields.uses.field
    local spend = S.Command("Spend", "", {a.set(a.ref(first.id), uses, 1)})
    local setup = {entities = catalog:finish(), definitions = {spend}}
    assert(not pcall(create, tool, "lamp"))
    local spec = graph:compile(S.Compose(setup, group:library()))
    local match = require("lua.strata").open(arg[1], spec)
    assert(match:submit(1, "Spend", {}))
    for _, current in ipairs({match, match:restore(match:save()):replay()}) do
        assert(#current:entities() == 2)
        assert(current:at(nil, 1, uses) == 1 and current:at(nil, 2, uses) == 3)
        local source = current:record("ThingInstance", "1")
        assert(source.concept == tool.id and source.key == "lamp")
        assert(current:record("ThingInstance", "2").key == source.key)
        assert(current:record(source.collection, source.key).uses == 3)
        assert(current:record(source.collection, "spare").name == "Spare")
        assert(not current:has_record("Symbol", "Concept.tool.lamp"))
    end
end

loadedModels()

-- The same declaration can open independent matches without a setup script.
local function opening()
    local group, graph = S.Definitions(), S.Catalog()
    local room = S.Concept(S.Thing) {}:create()
    local item = S.Concept(S.Thing) {name = S.Parameter.text}
    assert(not pcall(item.createAll, item))
    local rows = {lamp = {name = "Lamp"}, book = {name = "Book"}}
    item:createAll(rows)
    rows.book.name = "Changed"
    assert(not pcall(item.createAll, item))

    local C = group:defineAll({room = room, item = item})
    assert(not pcall(C.item.create, C.item, "missing"))
    group:declare(graph)
    assert(not pcall(C.room.create, C.room))

    local entities = group:creation():finish()
    assert(#entities == 3 and entities[1][C.room.id])
    assert(group:creation():finish()[2] ~= entities[2])
    local spec = graph:compile(S.Compose({entities = entities}, group:library()))
    local match = require("lua.strata").open(arg[1], spec)
    for _, current in ipairs({match, match:restore(match:save()):replay()}) do
        assert(current:query(1, "item", {1}) == 0)
        assert(current:query(1, "item", {2}) == 1)
        local book = current:record("ThingInstance", "2")
        assert(book.concept == C.item.id and book.key == "book")
        assert(current:record(book.collection, book.key).name == "Book")
        assert(current:record("ThingInstance", "3").key == "lamp")
    end
end

opening()
