-- Keep one writer's accepted bytes for a group of related records. A component
-- can update its own section without acquiring authority over any other section.
local Codec = require("memoria.records.codec")
local Issue = require("memoria.issue")
local Sections = require("memoria.records.sections")
local Group = {}
Group.__index = Group

local function failure(group, reason)
    local problem = Issue.wrap(reason, "codec")
    problem.key = group.key
    return nil, problem
end

local function snapshot(layout, read, size)
    local encoded = layout:unpack(read(size))
    return { encoded = encoded, values = layout:decode(encoded) }
end

function Group:load()
    local state, info = self.store:load_into(self.key, function(read, size)
        return snapshot(self.layout, read, size)
    end)
    if not state and info.code ~= "missing" then return nil, info end
    self.values = state and state.encoded or {}
    self.version = self.version + 1
    self.uncertain = false
    if not state then return nil, info end
    return state.values, info
end

local function unavailable(group)
    if group.uncertain then return Issue.new("uncertain", "Reload the group before continuing") end
    if not group.values then return Issue.new("unread", "Load the group before using sections") end
end

function Group:snapshot()
    local problem = unavailable(self)
    if problem then return failure(self, problem) end
    local ok, value = pcall(self.layout.decode, self.layout, self.values)
    if not ok then return failure(self, value) end
    return value
end

function Group:save(changes)
    local problem = unavailable(self)
    if problem then return failure(self, problem) end
    local bytes
    local info, issue = self.store:save_from(self.key, function(write)
        bytes = self.layout:merge(self.values, changes)
        return write(self.layout:pack(bytes))
    end)
    if not info then
        self.uncertain = issue.code == "uncertain"
        return nil, issue
    end
    self.values = bytes
    return info
end

-- Whole-group imports must supply every member and retire all pre-import views.
function Group:replace(values)
    for name in pairs(self.layout.members) do
        if type(values) ~= "table" or rawget(values, name) == nil then
            return failure(self, Issue.new("invalid", "Missing section " .. name))
        end
    end
    local info, issue = self:save(values)
    if info then self.version = self.version + 1 end
    return info, issue
end

function Group:section(name)
    local codec = assert(self.layout.members[name], "Unknown record section")
    local group, version, section = self, self.version, {}
    local observed = group.values and group.values[name]
    local function valid()
        if group.version ~= version then return Issue.new("stale", "Rebind sections after reloading") end
        return unavailable(group)
    end
    function section:load()
        local problem = valid()
        if problem then return failure(group, problem) end
        local bytes = group.values[name]
        if not bytes then return failure(group, Issue.new("missing", "No saved " .. name)) end
        local ok, value = pcall(Codec.decode, codec, bytes, name)
        if not ok then return failure(group, value) end
        observed = bytes
        return value
    end
    function section:save(value)
        local problem = valid()
        if problem then return failure(group, problem) end
        if observed ~= group.values[name] then
            return failure(group, Issue.new("stale", "Reload " .. name .. " before saving"))
        end
        local info, issue = group:save { [name] = value }
        if info then observed = group.values[name] end
        return info, issue
    end
    return section
end

function Group:backup()
    return self.store:backup(self.key)
end

function Group:restore(bytes)
    local retained
    local info, issue = self.store:restore_checked(self.key, bytes, function(read, size)
        retained = snapshot(self.layout, read, size)
        return true
    end)
    if not info then
        if issue.code == "uncertain" then self.uncertain = true end
        return nil, issue
    end
    self.uncertain = false
    self.values = retained.encoded
    self.version = self.version + 1
    return info
end

return function(store, key, codecs)
    return setmetatable({ store = store, key = key, layout = Sections.new(codecs), version = 0 }, Group)
end
