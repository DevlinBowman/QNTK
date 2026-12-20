-- Compile named Thing properties from the standard parameter checks. Mutable
-- numbers use native fields, while text and declaration handles use setup records.
local Parameter = require("lua.standard.authoring.parameter")
local validate = require("lua.standard.authoring.contract").validateValues
local ordered = require("lua.standard.symbols.order")
local Symbol = require("lua.symbol")
local record, _, _, original = require("lua.standard.symbols.expansions")("Thing instance", nil, true)
local Properties = {}

function Properties.declare(group, name, checks)
    if not next(checks) then return end
    local fields = {}
    for _, key in ipairs(ordered(checks)) do
        assert(type(key) == "string" and key:match("^[%a_][%w_]*$"), "invalid Thing property")
        local path = name .. "." .. key
        local info = Parameter.describe(checks[key])
        if info.kind == "integer" then
            info.field = group:field(path, "int", 0)
            if info.omittable then
                info.present = group:field(path .. ".present", "bool", false)
            end
        else
            assert(info.kind == "text" or info.kind == "Action", path .. " unsupported Thing property")
        end
        fields[key] = info
    end
    return fields
end

function Properties.instance(symbol, fragment, id, values)
    local path = symbol.id .. "[" .. tostring(id) .. "]"
    if values == nil then values = {} end
    local model, data
    if type(values) == "string" or type(values) == "number" then
        model = values
        data = symbol:model(model)
    else
        assert(not Symbol.is(values), path .. " expected data or a model key")
        data = validate(fragment.properties, values, path)
    end

    return Properties.stamp(symbol, {id = id}, data, model)
end

function Properties.stamp(symbol, entity, data, model)
    entity[symbol.id] = true
    local fixed = {}
    for key, info in pairs(symbol.fields or {}) do
        local value = data[key]
        if info.field then
            entity[info.field.name] = value
            if info.present then entity[info.present.name] = value ~= nil end
        elseif not model then
            fixed[key] = value
        end
    end

    record({symbol = symbol, id = entity.id, model = model, values = fixed}, entity)
    return entity
end

-- Use one address for publication, instance links and setup inspection.
function Properties.collection(symbol)
    return symbol.id .. ".models"
end

-- Reference a loaded row once regardless of the number of live copies.
-- Inline instances retain their original per-entity records.
local function publish(records, collection, key, values)
    local rows = records[collection] or {}
    assert(not rows[key], "duplicate record " .. collection .. "." .. key)
    rows[key] = values
    records[collection] = rows
end

local function instance(graph, records, entity, item, link)
    local symbol, id = item.symbol, tostring(item.id)
    assert(graph.ids[symbol.id] == symbol, "foreign Thing " .. symbol.id)
    assert(entity.id == item.id and entity[symbol.id], "changed instance of " .. symbol.id)
    local source = {concept = symbol.id}
    if item.model then
        source.collection = Properties.collection(symbol)
        source.key = tostring(item.model)
        assert(records[source.collection][source.key], "unknown model " .. source.key)
    elseif next(item.values) then
        link(symbol, "instances." .. id, item.values)
        source.collection, source.key = symbol.id, id
        publish(records, symbol.id, id, item.values)
    end
    publish(records, "ThingInstance", id, source)
end

function Properties.compile(graph, game)
    local exports
    local function link(symbol, site, values)
        for _, key in ipairs(ordered(values)) do
            local value = values[key]
            if Symbol.is(value) then
                exports = exports or Symbol.programs(game.definitions)
                local name = Symbol.programName(exports, value)
                assert(exports[name], "missing program " .. value.id)
                graph:use(symbol, site .. "." .. key, value)
            end
        end
    end

    -- Linking an Action can add a symbol to the graph during traversal.
    local families = {}
    for _, symbol in pairs(graph.ids) do
        if symbol.classification == "Thing" and type(symbol.keys) == "function" then
            families[symbol.id] = symbol
        end
    end
    for _, id in ipairs(ordered(families)) do
        local symbol = families[id]
        for _, key in ipairs(symbol:keys()) do
            local row = symbol:model(key)
            link(symbol, "models." .. key, row)
            publish(game.records, Properties.collection(symbol), tostring(key), row)
        end
    end
    for _, entity in ipairs(game.entities or {}) do
        local item = original(entity)
        if item then instance(graph, game.records, entity, item, link) end
    end
end

return Properties
