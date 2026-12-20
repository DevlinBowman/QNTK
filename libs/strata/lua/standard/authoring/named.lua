-- A Lua table supplies the name after its values are constructed. Keep
-- the author's options intact until a definitions group binds that name.
local args = require("lua.authoring.arguments")
local symbols = require("lua.symbol")
local ordered = require("lua.standard.symbols.order")
local record, verified, _, original = require("lua.standard.symbols.expansions")("concept declaration")
local surface = require("lua.standard.authoring.surface")
local Named = {}

local function zone(group, name, options)
    if options.accepts == nil then
        if not group.anyEntity then
            group.anyEntity = group:concept("Strata.Entity", {
                where = function() return true end,
            })
        end
        options.accepts = group.anyEntity
    end
    return group:zone(name, options)
end

local function participants(group, name, options)
    for key in pairs(options) do
        assert(key == "seats" or key == "eligible" or key == "list", "unknown participant option " .. tostring(key))
    end
    return group:participants(name, options)
end

local function thing(group, name, options)
    return group:thing(name, options)
end

-- A declaration file can supply a table before the catalog assigns its key.
-- Binding runs the same load operation as an explicit call on the bound Thing.
local function withRows(self, rows)
    assert(verified(self) and self.bind == thing, "expected a Thing declaration")
    assert(not self.rows, "Thing already loaded")
    assert(type(rows) == "table", "expected Thing data")
    self.rows = symbols.snapshot(rows)
    return record(self)
end

local loadRows = args.method("Thing:load", withRows)

local createAll = args.method("Thing:createAll", function(self, rows)
    if rows ~= nil then withRows(self, rows) end
    assert(verified(self) and self.bind == thing, "expected a Thing declaration")
    assert(self.rows, "expected Thing data")
    assert(not self.batch, "Thing batch already requested")
    self.batch = true
    return record(self)
end)

local create = args.method("Thing:create", function(self, values)
    assert(verified(self) and self.bind == thing, "expected a Thing declaration")
    if values == nil then values = {} end

    self.initial = self.initial or {}
    table.insert(self.initial, symbols.snapshot(values))
    return record(self)
end)

local checkRow = args.method("Thing:check", function(self, row)
    assert(verified(self) and self.bind == thing, "expected a Thing declaration")
    return require("lua.standard.authoring.contract").validateValues(self.options, row, "Thing")
end)

function Named.constructor(family)
    local bind, label
    if family == require("lua.standard.membership.zone") then
        bind, label = zone, "Zone"
    elseif family == require("lua.standard.participants.roster") then
        bind, label = participants, "Participants"
    elseif family == require("lua.standard.authoring.definition").Thing then
        bind, label = thing, "Thing"
    else
        error("unsupported standard concept")
    end
    return args.call("Concept(Std." .. label .. ")", function(options)
        assert(type(options) == "table", "expected " .. label .. " options")
        local entry = {bind = bind, options = symbols.snapshot(options)}
        if bind == thing then
            entry.load = loadRows
            entry.check = checkRow
            entry.create = create
            entry.createAll = createAll
        end
        return record(entry)
    end)
end

function Named.bind(group, entries)
    assert(type(entries) == "table", "expected named concept declarations")
    local bound = {}
    for _, name in ipairs(ordered(entries)) do
        assert(type(name) == "string" and name ~= "", "expected a concept name")
        local entry = entries[name]
        assert(verified(entry), name .. " expected a concept declaration")
        bound[name] = entry.bind(group, name, symbols.snapshot(entry.options))
        if entry.rows then bound[name]:load(entry.rows) end
        if entry.batch then bound[name]:createAll() end
        for _, values in ipairs(entry.initial or {}) do
            bound[name]:create(values)
        end
        if entry.bind == zone and entry.options.accepts == nil then
            local source = original(bound[name])
            source.supplied.accepts = nil
            record(source, bound[name])
        end
    end
    return bound
end

-- The producing fragment knows the role and the exact declaration. Keep
-- only detached metadata. Fact names need no invented Symbol identity.
local function source(family, path, options)
    local supplied = {}
    for key in pairs(options) do supplied[key] = true end

    return {
        family = family, provider = surface.provider(path), supplied = supplied,
        outputs = {},
    }
end

local function output(definition)
    local symbol = definition.declaration
    return {
        name = definition.name, id = symbol and symbol.id, kind = symbol and symbol.kind,
        execution = definition.kind, parameters = definition.params, result = definition.result,
    }
end

function Named.zone(symbol, fragment, options)
    local info = source("Zone", "Zone.define", options)
    info.field = fragment.field
    for role, definition in pairs(fragment.calls) do
        info.outputs[role] = output(definition)
    end
    for role, fact in pairs(fragment.facts) do
        info.outputs[role] = output(fact)
    end
    record(info, symbol)
end

function Named.participants(fragment, options)
    local info = source("Participants", "Participants.define", options)
    local roles = {}
    for role, value in pairs(fragment) do
        if symbols.is(value, "Query") then roles[value] = role end
    end

    info.programs = {}
    for _, definition in ipairs(fragment.definitions) do
        if definition.declaration ~= fragment.member then
            table.insert(info.programs, definition.name)
            local role = roles[definition.declaration]
            if role then info.outputs[role] = output(definition) end
        end
    end
    record(info, fragment.member)
end

function Named.describe(symbol)
    local entry = original(symbol)
    if entry then return entry end
    if symbol.kind == "Concept" and symbol.classification == "Thing" and not symbol.extends then
        local info = source("Thing", "Thing", {fields = symbol.fields})
        if type(symbol.keys) == "function" and #symbol:keys() > 0 then
            info.models = require("lua.standard.authoring.properties").collection(symbol)
        end
        info.storage = {}
        for _, property in pairs(symbol.fields or {}) do
            if property.field then info.storage[property.field.id] = property.field.name end
            if property.present then info.storage[property.present.id] = property.present.name end
        end
        return info
    end
end

return Named
