-- Resolve explicit package references at mount. A scope indexes only subscribed
-- cells and publishes an edit across its inheriting trees as one revision.
local Handles = require("forma.foundation.handles")
local Packages = require("forma.authoring.packages")
local Properties = require("forma.authoring.properties")
local Publication = require("forma.geometry.publication")
local Values = require("forma.runtime.properties.values")
local methods = {}
local wrap, read = Handles.family("Forma scope", methods)
local Scopes = {}

local function resolve(s, ref, edits, owner)
    while s do
        local value = s.overrides[ref]
        if s == owner and edits[ref] ~= nil then value = edits[ref] end
        if value ~= nil then return value end
        s = s.parent
    end
    return ref.default
end

local function attach(s, ref, cell)
    local users = assert(s.index[ref.package], "undeclared package " .. ref.path)
    users[ref] = users[ref] or setmetatable({}, { __mode = "k" })
    cell.value, cell.source = resolve(s, ref), "scope"
    cell.users = users[ref]
    cell.users[cell] = true
end

function Scopes.read(scope)
    if scope ~= nil then return assert(read(scope), "expected a Forma scope") end
end

function Scopes.new(spec)
    local index = {}
    for _, package in ipairs(spec.packages) do
        assert(Packages.read(package) and not index[package], "expected a distinct package")
        index[package] = {}
    end
    return wrap { index = index, overrides = {}, attach = attach }
end

local function validate(s, patch)
    local edits = {}
    for package, fields in pairs(patch) do
        assert(s.index[package], "undeclared package")
        for name, value in pairs(fields) do
            local ref = Properties.reference(package.values[name])
            edits[ref] = Properties.validate(ref.rule, value, ref.path)
        end
    end
    return edits
end

function methods:extend(patch)
    local s = read(self)
    return wrap { parent = s, index = s.index, overrides = validate(s, patch or {}), attach = attach }
end

local function source(cell, scope, ref)
    local current, shadow = cell.uses[1].visit.tree.scope, false
    while current do
        if current == scope then
            if cell.source ~= "scope" then return "instance" end
            return shadow and "override" or "linked"
        end
        if current.overrides[ref] ~= nil then shadow = true end
        current = current.parent
    end
end

function methods:impact(token)
    local scope = read(self)
    local ref = assert(Properties.reference(token), "expected a package reference")
    local index = assert(scope.index[ref.package], "undeclared package")
    local report = {}
    for cell in pairs(index[ref] or {}) do
        local state = source(cell, scope, ref)
        if state then
            local use = cell.uses[1]
            report[#report + 1] = {
                ui = use.visit.tree.name, path = use.visit.path .. "." .. use.field,
                source = state, value = cell.value, consumers = #cell.uses,
            }
        end
    end
    return report
end

local function affected(s, edits)
    local changes, trees = {}, {}
    for ref in pairs(edits) do
        for cell in pairs(s.index[ref.package][ref] or {}) do
            local use = cell.uses[1]
            local tree = use.visit.tree
            local value = resolve(tree.scope, ref, edits, s)
            if cell.source == "scope" and value ~= cell.value then
                assert(not tree.busy and not cell.claim and not cell.run, ref.path .. " is busy")
                changes[#changes + 1] = { cell = cell, value = value, old = cell.value }
                trees[tree] = true
            end
        end
    end
    return changes, trees
end

local function publish(changes, trees)
    for tree in pairs(trees) do
        if tree.root.dirty then Publication.prepare(tree) end
    end
    for _, edit in ipairs(changes) do
        edit.cell.value = edit.value
        Values.geometry(edit.cell)
    end
    local staged = {}
    local ok, reason = pcall(function()
        for tree in pairs(trees) do
            if tree.root.dirty then
                staged[tree] = {}
                Publication.stage(tree, staged[tree])
            end
        end
    end)
    if not ok then
        for _, edit in ipairs(changes) do edit.cell.value = edit.old end
    end
    for tree in pairs(trees) do
        if tree.root.dirty then Publication.finish(tree, staged[tree], ok) end
    end
    if not ok then error(reason, 0) end
    for tree in pairs(staged) do tree.presented = false end
    for _, edit in ipairs(changes) do Values.appearance(edit.cell) end
end

function methods:update(patch)
    local s = read(self)
    local edits = validate(s, patch)
    local changes, trees = affected(s, edits)
    publish(changes, trees)
    for ref, value in pairs(edits) do s.overrides[ref] = value end
    return #changes
end

function methods:inherit(token)
    local s = read(self)
    local ref = assert(Properties.reference(token), "expected a package reference")
    assert(s.index[ref.package], "undeclared package")
    if s.overrides[ref] == nil then return 0 end
    local changes, trees = affected(s, { [ref] = resolve(s.parent, ref) })
    publish(changes, trees)
    s.overrides[ref] = nil
    return #changes
end

return Scopes
