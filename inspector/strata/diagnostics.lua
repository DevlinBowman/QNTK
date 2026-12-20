-- Keep the compiler's original indexes for navigation. Summarize a finding
-- before exposing its underlying location, decision and execution details.
local Rows = require("inspector.inspection.rows")
local Declarations = require("inspector.strata.declarations")
local Diagnostics = {}

local groups = {
    {"Problem", "message", "hint", "detail", "code"},
    {"Definition", "constraint", "action", "operation", "parameter", "requirement", "role"},
    {"Location", "category", "stage", "kind", "instruction", "opcode", "operand"},
    {"Decision", "request", "chooser", "eligible", "minimum", "requested", "effective", "outcome"},
    {"Runtime", "revision", "actor", "owner", "subject", "work", "batch", "attempt", "proposed_owner"},
}

local function grouped(issue)
    local data, seen = {}, {}
    local order = {}
    for _, keys in ipairs(groups) do
        local name, values = keys[1], {}
        for i = 2, #keys do
            local key = keys[i]
            if issue[key] ~= nil then
                values[key], seen[key] = issue[key], true
                order[#order + 1] = {group = name, key = key}
            end
        end
        if next(values) then data[name] = values end
    end
    for key, value in pairs(issue) do
        if not seen[key] then
            data.Other = data.Other or {}
            data.Other[key] = value
        end
    end
    return data, order
end

local function links(source, issue)
    local result = {}
    if source.catalog and source.catalog.Definitions[issue.operation] then
        result.operation = Declarations.program(issue.operation)
    end
    for id, record in pairs(source.records and source.records.Symbol or {}) do
        if record.kind == "Concept" and issue.role == "concept" and record.name == issue.constraint then
            result.constraint = Declarations.link(id)
        elseif record.kind == "Action" and record.name == issue.action then
            result.action = Declarations.link(id)
        end
    end
    return result
end

local function detail(source, issue, path, offset)
    local title = "Diagnostics / " .. (issue.constraint or issue.code or tostring(path[2]))
    local data, order = grouped(issue)
    local refs = links(source, issue)
    for key in pairs(refs) do data.Definition[key] = nil end
    if path[3] then return Rows.tree(title, data, path, offset, 3) end

    local rows = Rows.new(title, offset)
    for _, entry in ipairs(order) do
        local key = entry.key
        if entry.group == "Problem" or refs[key] then
            rows:add(key, issue[key], refs[key])
        end
    end
    for _, name in ipairs({"Definition", "Location", "Decision", "Runtime", "Other"}) do
        local values = data[name]
        if values and next(values) then
            local summary = table.concat(Rows.keys(values), ", ")
            rows:add(name, summary, {key = name})
        end
    end
    return rows
end

function Diagnostics.read(source, issues, path, offset)
    if path[2] then return detail(source, issues[path[2]], path, offset) end
    local rows = Rows.new("Diagnostics", offset)
    local categories = {}
    for i, issue in ipairs(issues) do
        local key = issue.category or issue.stage or "Other"
        categories[key] = categories[key] or {}
        table.insert(categories[key], i)
    end
    for _, category in ipairs(Rows.keys(categories)) do
        for _, i in ipairs(categories[category]) do
            local issue = issues[i]
            local name = issue.constraint or issue.code or tostring(i)
            rows:add(category .. " · " .. name, issue.message, {key = i})
        end
    end
    return rows
end

return Diagnostics
