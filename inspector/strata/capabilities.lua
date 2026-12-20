-- Follow a declaration's recorded outputs and their actual execution types.
-- Resolve live memberships only when examining a particular storage field.
local Rows = require("inspector.inspection.rows")
local Standard = require("inspector.strata.standard")
local Capabilities = {}

local function groups(origin)
    local result = {}
    for role, output in pairs(origin.outputs) do
        local group = output.kind or output.execution
        local keys = result[group] or {}
        table.insert(keys, role)
        result[group] = keys
    end
    return result
end

function Capabilities.links(source, rows, origin)
    rows:add("Native", origin.native, Standard.link(origin.provider))
    if next(origin.outputs) then
        rows:add("Capabilities", "Operations and facts", {key = "Capabilities"})
    end
    if origin.field then
        rows:add("Storage", origin.field, {tab = "strata", route = {"Fields", origin.field}})
        if source.session then
            rows:add("Membership", "Owners with members", {key = "Membership"})
        end
    end
    if not source.session then return end
    if origin.models then
        rows:add("Models", origin.models, {tab = "strata", route = {"Records", origin.models}})
    end
    if origin.storage then
        rows:add("Instances", "Live setup copies", {key = "Instances"})
    end
end

local function outputs(origin, id, offset)
    local rows = Rows.new(id .. " / Capabilities", offset)
    local byKind = groups(origin)
    for _, kind in ipairs(Rows.keys(byKind)) do
        local roles = byKind[kind]
        table.sort(roles)
        for _, role in ipairs(roles) do
            local output = origin.outputs[role]
            local label = output.kind and output.kind .. " · " .. role or role
            local value = output.execution
            if output.result then value = value .. " → " .. output.result end
            local route = {"Definitions", output.name}
            if output.id then route = {"Declarations", output.id} end
            rows:add(label, value, {tab = "strata", route = route})
        end
    end
    return rows
end

local function membership(source, field, offset)
    local rows = Rows.new(field .. " / Membership", offset)
    local revision = source.session:revision()
    local page = source.membershipPage
    if not page or page.session ~= source.session or page.revision ~= revision or page.field ~= field then
        page = {session = source.session, revision = revision, field = field, owners = {}}
        for _, id in ipairs(source.ids) do
            local members = source.session:at(nil, id, field)
            if #members > 0 then table.insert(page.owners, {id = id, count = #members}) end
        end
        source.membershipPage = page
    end

    rows:append(#page.owners, function(i)
        local owner = page.owners[i]
        return "Object #" .. owner.id, owner.count .. " in " .. field,
            {tab = "strata", route = {"Objects", owner.id, field}}
    end)
    return rows
end

function Capabilities.read(source, path, offset)
    local id, section = path[2], path[3]
    local origin = source.catalog.origins[id]
    if section == "Capabilities" then return outputs(origin, id, offset) end
    if section == "Membership" then return membership(source, origin.field, offset) end

    local rows = Rows.new(id .. " / Instances", offset)
    for _, entity in ipairs(source.instances[id] or {}) do
        if source.live[entity] then
            rows:add("Object #" .. entity, source.labels[entity], {object = entity})
        end
    end
    return rows
end

return Capabilities
