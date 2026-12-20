-- Browse Strata's actual callable surface and follow a constructor to
-- the declarations for which Strata recorded it as the provider.
local Rows = require("inspector.inspection.rows")
local tree = require("inspector.strata.standard_tree")
local Standard = {}

function Standard.link(provider)
    if not provider then return end
    return tree.link(provider.scope, provider.name)
end

local function matches(catalog, scope, key)
    local ids = {}
    for id, origin in pairs(catalog and catalog.origins or {}) do
        local provider = origin.provider
        if provider and provider.scope == scope and provider.name == key then
            table.insert(ids, id)
        end
    end
    table.sort(ids)
    return ids
end

local function details(source, scope, key, call, offset)
    local rows = Rows.new("Std." .. scope .. "." .. key, offset)
    if call.help then rows:add("Purpose", call.help) end
    rows:add("Call", "Std." .. key .. call.signature)
    if call.access then rows:add("Authoring", call.access) end
    for _, path in ipairs(call.paths) do
        rows:add("Implementation", "Std." .. path)
    end
    rows:add("Source", call.file .. " · " .. call.line)

    local ids = matches(source.catalog, scope, key)
    rows:append(#ids, function(i)
        local id = ids[i]
        local family = source.catalog.origins[id].native
        return id, family, {tab = "strata", route = {"Declarations", id}}
    end)
    return rows
end

-- Count every descendant so a closed branch can skip entire page windows.
local function append(rows, node, prefix)
    for i, child in ipairs(node.children) do
        local last = i == #node.children
        local guide = prefix and (prefix .. (last and "└─" or "├─"))
        local index = rows.count + 1
        local link = {key = child.name, route = child.route, guide = guide}
        rows:add(child.name, child.description, link)

        if child.children then
            local nextPrefix = prefix and (prefix .. (last and "  " or "│ ")) or ""
            append(rows, child, nextPrefix)
            rows.branches[index] = rows.count - index
        end
    end
end

function Standard.read(source, path, offset)
    local node = tree.resolve(path)
    if node.call then return details(source, path[2], node.name, node.call, offset) end

    local title = path[2] and table.concat(path, " / ") or "Strata / Standard"
    local rows = Rows.new(title, offset)
    rows.branches = {}
    append(rows, node)
    return rows
end

return Standard
