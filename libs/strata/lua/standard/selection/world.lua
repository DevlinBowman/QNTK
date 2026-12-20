-- Find live instances using the game's own predicates. Rule expressions
-- and trusted session reads share the source, order and perspective.
local Symbol = require("lua.symbol")
local arguments = require("lua.authoring.arguments")
local predicate = require("lua.standard.rulebook.predicate")
local criterion = require("lua.standard.selection.criterion")
local a = require("lua.author")
local unpackValues = table.unpack or rawget(_G, "unpack")
local World = {}

-- An ordered selection or indexed relation already supplies its own
-- population. A standalone predicate ranges over the live world.
local function plan(actor, source, ...)
    local tests = arguments.pack("filter restrictions", ...)
    for _, test in ipairs(tests) do criterion.check(test) end

    if Symbol.is(source, "Selector") then
        assert(Symbol.is(source.items, "Query") and not source.work, "expected an entity selection")
        local args = source.contextual and {actor, actor} or {}
        return source.items, args, tests
    end

    predicate.check(source)
    if source.kind == "Relation" and source.members then
        return source.members, {actor}, tests
    end

    table.insert(tests, 1, source)
    return nil, {}, tests
end

local function expression(source, ...)
    local actor = a.actor()
    local query, args, tests = plan(actor, source, ...)
    local items = query and query(unpackValues(args)) or a.entities()
    if #tests == 0 then return items, true end

    local item = a.var("filter.item")
    local matches
    for _, test in ipairs(tests) do
        matches = predicate.combine(matches, criterion.test(test, actor, item))
    end

    return items, matches
end

function World.filter(source, ...)
    local items, test = expression(source, ...)
    if test == true then return items end
    return a.filter(items, "filter.item", test)
end

function World.any(source, ...)
    local items, test = expression(source, ...)
    if test == true then return a.lt(0, a.count(items)) end
    return a.any(items, "filter.item", test)
end

local function matches(readers, item)
    for _, accepts in ipairs(readers) do
        if not accepts(item) then return false end
    end
    return true
end

function World.read(session, actor, source, ...)
    local query, args, tests = plan(actor, source, ...)
    local readers = {}
    for i, test in ipairs(tests) do
        readers[i] = criterion.reader(session, actor, test)
    end

    local items = query and session:query_items(actor, query, args) or session:entities()
    if #tests == 0 then return items end

    local result = {}
    for _, item in ipairs(items) do
        if matches(readers, item) then
            table.insert(result, item)
        end
    end
    return result
end

return World
