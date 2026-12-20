-- Link each compiled program to its immediate calls and retained executions.
-- Keep possible sites separate from actual events in the current branch.
local Rows = require("inspector.inspection.rows")
local Symbols = require("lua.standard").Symbols
local Declarations = require("inspector.strata.declarations")
local Definitions = {}

local function history(source, name, offset)
    local trace = source.trace
    local progress = trace:index()
    if progress then return progress end

    local events = source.session:events(name)
    local rows = Rows.new(name .. " / History", offset)
    rows:append(#events, function(i)
        local event = events[#events - i + 1]
        local pos = source.session:position(event)
        local label, value, link = trace:label(pos)
        link.tab, link.route = "trace", {pos}
        return label, value, link
    end)
    return rows
end

-- Keep only the current definition's direct links. Refreshing the open
-- panel should not walk the entire game on every frame.
local function consequences(source, name, definition)
    local page = source.definitionPage
    if page and page.definition == definition then return page.links end

    local links = {}
    if definition.contract and definition.contract.produces then
        definition.contract.produces = source.session:produces(name)
    end
    for _, edge in ipairs(source.session:consequences(name)) do
        if Symbols.name(edge.owner) == name then
            local target = Symbols.name(edge.target)
            local kind = source.catalog.Definitions[target].kind
            local site = (edge.after or "body") .. " #" .. edge.instruction
            links[#links + 1] = {name = target, description = kind .. " · " .. site}
        end
    end
    source.definitionPage = {definition = definition, links = links}
    return links
end

-- The compiler records program ownership even before a game can open.
-- Keep supporting queries attached to the declaration that provided them.
local function programs(definitions, offset)
    local names = Rows.keys(definitions)
    local rows = Rows.new("Strata / Definitions", offset)
    rows:append(#names, function(i)
        local name = names[i]
        local def = definitions[name]
        local kind = def.kind
        if def.result ~= "void" then kind = kind .. " → " .. def.result end
        if def.declaration then kind = kind .. "  ·  " .. def.declaration end
        return name, kind, {key = name}
    end)
    return rows
end

function Definitions.read(source, path, offset)
    local name = path[2]
    if path[3] == "History" then return history(source, name, offset) end

    local definitions = source.catalog.Definitions
    if not name then return programs(definitions, offset) end
    local definition = definitions[name]
    local calls = {}
    if source.session and definition and (definition.kind == "command" or definition.kind == "procedure") then
        calls = consequences(source, name, definition)
    end

    local links
    if definition and #path == 2 then
        links = {
            declaration = Declarations.link(definition.declaration),
            zone = Declarations.link(definition.zone),
            generatedBy = Declarations.link(definition.generatedBy),
            action = definitions[definition.action] and Declarations.program(definition.action),
        }
    end
    local rows = Rows.tree("Strata / Definitions", definitions, path, offset, 2, links)
    if #path ~= 2 or not source.trace then return rows end

    rows:add("History", "Retained occurrences", {key = "History"})
    for _, call in ipairs(calls) do
        rows:add(call.name, call.description, Declarations.program(call.name))
    end
    return rows
end

return Definitions
