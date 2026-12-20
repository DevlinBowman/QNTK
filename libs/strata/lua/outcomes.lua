-- Use the frozen catalog for trusted inspection and final admission of
-- generated outcome readers. The public vocabulary controls disclosure.
local ffi = require("ffi")
local consequences = require("lua.standard.consequences")
local M = {}

local function readRows(lib, handle, operation, inspect, layout, decode)
    local count = ffi.new("uint32_t[1]")
    local function read(out, capacity)
        if inspect(handle, operation, out, capacity, count) == 0 then
            error(ffi.string(lib.st_error()), 0)
        end
    end

    read(nil, 0)
    if count[0] == 0 then return {} end

    local rows = ffi.new(layout, count[0])
    read(rows, count[0])

    local result = {}
    for i = 0, count[0] - 1 do
        result[i + 1] = decode(rows[i])
    end
    return result
end

local function names(lib, handle, operation)
    return readRows(lib, handle, operation, lib.st_produces, "const char *[?]", ffi.string)
end

function M.edges(session, operation)
    local reader = session.signatures
    local name = reader:program(operation)

    local function decode(row)
        return {
            owner = reader:reference(ffi.string(row.owner)),
            target = reader:reference(ffi.string(row.target)),
            instruction = tonumber(row.instruction),
            after = row.after ~= nil and ffi.string(row.after) or nil,
        }
    end

    local lib = session.lib
    return readRows(lib, session.handle, name, lib.st_consequences, "st_consequence[?]", decode)
end

function M.public(session, operation)
    local reader = session.signatures
    local name = reader:program(operation)
    local result = {}

    for _, event in ipairs(names(session.lib, session.handle, name)) do
        if reader.occurrences[event] then result[#result + 1] = event end
    end
    return result
end

local function reject(reader, source, instruction, message)
    error({
        category = "catalog", stage = "compile", code = "compile.unavailable_consequence",
        operation = reader, instruction = instruction, action = source.action,
        constraint = source.event, message = message,
    }, 0)
end

-- Keep a link to the original projection and check its actual instruction.
-- A compact replacement must preserve the same selection.
function M.collect(context, item, tokens)
    local source = item.measurement
    if type(source) ~= "table" then return end

    local position
    for i, token in ipairs(tokens) do
        if token.op == "outcomes" then
            if position or token.name ~= source.event or token.member ~= source.distinct then
                reject(item.name, source, i, "changed outcome selection on " .. item.name)
            end
            position = i
        end
    end
    if not position then reject(item.name, source, 0, "missing outcome selection on " .. item.name) end

    context.readers[#context.readers + 1] = {reader = item.name, source = source, instruction = position}
end

local function fieldsMatch(source, action, fields)
    if source.quantity then
        local current = consequences.projectAction(action, source.event, fields, source.subject)
        return current and current.quantity == source.quantity and current.target == source.target
    end

    if source.role then return consequences.field(fields, source.event, source.role) == source.distinct end
    if not source.distinct then return true end
    for _, field in ipairs(fields) do
        if field.name == source.distinct then return true end
    end
    return false
end

function M.verify(lib, handle, definitions, readers)
    local byName, possible = {}, {}
    for _, def in ipairs(definitions) do byName[def.name] = def end

    for _, use in ipairs(readers) do
        local source = use.source
        local action, fact = byName[source.action], byName[source.event]
        if not possible[source.action] then
            local found = {}
            if consequences.publicAction(action) then
                for _, name in ipairs(names(lib, handle, source.action)) do found[name] = true end
            end
            possible[source.action] = found
        end

        if not (fact and fact.context and possible[source.action][source.event]) then
            reject(use.reader, source, use.instruction, source.action .. " has no public consequence " .. source.event)
        end
        if not fieldsMatch(source, action, fact.context) then
            reject(use.reader, source, use.instruction, "changed public fields on " .. source.event)
        end
    end
end

return M
