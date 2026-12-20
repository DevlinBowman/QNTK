-- Keep checked rows and opening requests on each Thing. Use the shared
-- creation catalog to allocate independent instances for every match.
local Symbol = require("lua.symbol")
local args = require("lua.authoring.arguments")
local ordered = require("lua.standard.symbols.order")
local sequence = require("lua.sequence")
local validate = require("lua.standard.authoring.contract").validateValues
local properties = require("lua.standard.authoring.properties")
local things = require("lua.standard.authoring.thing")
local Models = {}

local function keys(rows, path)
    assert(type(rows) == "table" and not getmetatable(rows), path .. " expected model rows")
    local names = ordered(rows)
    if type(names[1]) == "number" then
        sequence(rows, path)
    else
        for _, key in ipairs(names) do
            assert(key:match("^[%a_][%w_]*$"), path .. " invalid model key " .. key)
        end
    end
    return names
end

local function load(symbol, fragment, rows)
    assert(not fragment.published, symbol.id .. " already published")
    assert(not fragment.models, symbol.id .. " already loaded")
    local names = keys(rows, symbol.id)
    local function check(key, row)
        return validate(fragment.properties, row, symbol.id .. "[" .. key .. "]")
    end

    local models = things.resolve(symbol.id, check, rows, names)
    fragment.models = models
    fragment.keys = names
    return symbol
end

local function checked(thing, values)
    if type(values) == "string" or type(values) == "number" then
        thing:model(values)
        return values
    end

    if values == nil then values = {} end
    assert(not Symbol.is(values), "expected data or a model key")
    return thing:check(values)
end

-- Opening requests belong to the same fragment as its checked models.
-- Allocate physical IDs only when building a particular match.
local function opening(methods, owner, fragment)
    function methods:create(values)
        owner(self)
        assert(not fragment.published, self.id .. " already published")
        local input = checked(self, values)

        fragment.initial = fragment.initial or {}
        table.insert(fragment.initial, input)
        return self
    end

    function methods:createAll(rows)
        owner(self)
        assert(not fragment.published, self.id .. " already published")
        if rows ~= nil then self:load(rows) end
        assert(fragment.models, self.id .. " expected Thing data")
        assert(not fragment.batch, self.id .. " batch already requested")
        fragment.batch = true
        return self
    end
end

function Models.bind(name, fields, fragment)
    local methods = {}
    local symbol = Symbol.thing(name, {fields = fields}, methods)
    local function owner(self)
        assert(self == symbol, "expected " .. symbol.id)
    end

    function methods:check(row)
        owner(self)
        return validate(fragment.properties, row, symbol.id)
    end

    function methods:load(rows)
        owner(self)
        return load(symbol, fragment, rows)
    end

    function methods:keys()
        owner(self)
        return Symbol.snapshot(fragment.keys or {})
    end

    function methods:model(key)
        owner(self)
        local model = fragment.models and fragment.models[key]
        assert(model, symbol.id .. " unknown model " .. tostring(key))
        return Symbol.snapshot(model)
    end

    function methods:instance(id, values)
        owner(self)
        return properties.instance(symbol, fragment, id, values)
    end

    opening(methods, owner, fragment)
    args.exports(symbol.id .. ":", methods, true)
    return symbol
end

-- Build one physical catalog per setup. Its IDs, bindings and final entity
-- list belong to Creation, even when different Things use the same local key.
function Models.creation(group)
    local catalog = require("lua.standard.creation.catalog")({})

    local function allocate(thing, values)
        if type(values) ~= "table" then
            local entity, row = catalog:instance(thing.id .. "." .. values)
            return properties.stamp(thing, entity, row, values)
        end

        local id = catalog:add()
        return properties.stamp(thing, catalog.entities[id], values)
    end

    local function create(thing, values)
        assert(Symbol.is(thing, "Concept") and group.ids[thing.id] == thing and thing.instance,
            "expected a Thing from this group")
        return allocate(thing, checked(thing, values))
    end

    -- Allocate individual requests first so adding models to any batch
    -- leaves the IDs of explicitly created subjects unchanged.
    for index, fragment in ipairs(group.fragments) do
        if fragment.properties then
            local symbol = group.symbols[index]
            for _, key in ipairs(fragment.keys or {}) do
                catalog:define(symbol.id .. "." .. key, symbol:model(key), {})
            end
            for _, values in ipairs(fragment.initial or {}) do
                allocate(symbol, values)
            end
        end
    end
    for index, fragment in ipairs(group.fragments) do
        if fragment.properties and fragment.batch then
            for _, key in ipairs(fragment.keys) do
                allocate(group.symbols[index], key)
            end
        end
    end

    return catalog, args.call("create", create)
end

return Models
