-- Group the live Strata directory using the reference guide’s reading order.
-- Missing or outdated help leaves every real call available in its own scope.
local Rows = require("inspector.inspection.rows")
local surface = require("lua.standard.authoring.surface")
local Tree = {}
local directory
local root = debug.getinfo(1, "S").source:match("^@(.*)inspector/strata/standard_tree%.lua$")

local function add(parent, name)
    local route = {}
    for i, key in ipairs(parent.route) do route[i] = key end
    table.insert(route, name)

    local node = {name = name, route = route}
    table.insert(parent.children, node)
    parent.byName[name] = node
    return node
end

local function branch(parent, name)
    local node = add(parent, name)
    node.children, node.byName, node.count = {}, {}, 0
    return node
end

local function include(scope, groups, name, purpose, access)
    local call = scope.calls[name]
    if not call or scope.links[name] then return end

    local parent = scope
    scope.count = scope.count + 1
    for _, heading in ipairs(groups) do
        parent = parent.byName[heading] or branch(parent, heading)
        parent.count = parent.count + 1
        parent.description = parent.count .. (parent.count == 1 and " call" or " calls")
    end

    local node = add(parent, name)
    node.call = call
    call.help = purpose
    call.access = access
    node.description = purpose or call.signature
    scope.links[name] = node
end

-- Match the complete signature within its actual scope. Guide headings
-- describe navigation only and never change an API name or its owner.
local function annotate(index)
    local manual = root and io.open(root .. "docs/standard-capabilities.md", "r")
    if not manual then return end

    local scope, groups
    for line in manual:lines() do
        local level, heading = line:match("^(##+) (.+)$")
        if level == "##" then
            scope, groups = index.byName[heading], {}
        elseif scope and level then
            local depth = #level - 2
            while #groups >= depth do table.remove(groups) end
            table.insert(groups, heading)
        elseif scope then
            local name, signature, purpose, access =
                line:match("^| %[`Std%.(%w+)(%b())`%]%([^)]*%) | (.-) | (.-) |$")
            local call = scope.calls[name]
            if call and call.signature == signature then include(scope, groups, name, purpose, access) end
        end
    end
    manual:close()
end

local function build()
    local index = {route = {"Standard"}, children = {}, byName = {}}
    for _, section in ipairs(surface.directory()) do
        local scope = branch(index, section.name)
        scope.calls, scope.links = section.calls, {}
        scope.description = section.purpose
        for _, call in pairs(section.calls) do
            call.signature = "(" .. table.concat(call.parameters, ", ") .. ")"
        end
    end

    annotate(index)
    for _, scope in ipairs(index.children) do
        local group = scope.count > 0 and {"Other calls"} or {}
        for _, name in ipairs(Rows.keys(scope.calls)) do
            if not scope.links[name] then
                include(scope, group, name)
            end
        end
    end
    return index
end

function Tree.resolve(path)
    directory = directory or build()
    local node = directory
    for i = 2, #path do node = assert(node.byName[path[i]], "unknown standard branch") end
    return node
end

function Tree.link(scope, name)
    local node = Tree.resolve({"Standard", scope}).links[name]
    if node then return {tab = "strata", route = node.route} end
end

return Tree
