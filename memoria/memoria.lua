-- Expose durable opaque records. The application chooses when to save and
-- supplies the payload format. Memoria owns publication and recovery.
local Archive = require("memoria.storage.archive")
local Issue = require("memoria.issue")
local Publication = require("memoria.storage.publication")
local Snapshots = require("memoria.storage.snapshots")
local Store = {}
Store.__index = Store

local function locked(store, key, operation)
    if type(key) ~= "string" or #key > 80 or not key:match("^[a-z0-9][a-z0-9_-]*$") then
        return nil, Issue.new("key", "Use 1 to 80 lowercase letters, digits, underscores or hyphens, starting with a letter or digit")
    end
    local spec = { key = key, format = store.format, limit = store.limit,
        observed = store.observed, backend = store.backend }
    local ok, result, info = pcall(store.backend.locked, store.backend, key, function()
        return operation(spec)
    end)
    if ok then return result, info end
    local problem = Issue.wrap(result, "io")
    problem.key = key
    return nil, problem
end

local function current(spec)
    local best = Snapshots.select(spec)
    if not best then Issue.raise("missing", "No saved record") end
    return best
end

function Store:inspect(key)
    return locked(self, key, function(spec) return Snapshots.describe(current(spec)) end)
end

-- Observe a generation without decoding its payload. This is reserved for
-- explicit replacement when the host has decided against resuming a session.
function Store:observe(key)
    return locked(self, key, function(spec)
        local info = Snapshots.select(spec)
        spec.observed[key] = info or false
        if not info then Issue.raise("missing", "No saved record") end
        return Snapshots.describe(info)
    end)
end

-- Both explicit and on-load conversions hold the record lock throughout.
-- An on-load consumer must accept the staged bytes before publication.
local function migrate(spec, old, convert, validate)
    local function produce(write)
        return Snapshots.consume(spec, old, function(read, size)
            return convert(read, size, write)
        end)
    end
    return Publication.commit(spec, old, produce, true, validate)
end

function Store:load_into(key, consume, migrations)
    return locked(self, key, function(spec)
        local info, convert = Snapshots.select(spec, false, migrations)
        if not info then
            spec.observed[key] = false
            Issue.raise("missing", "No saved record")
        end
        if convert then
            local result
            local function validate(read, size)
                local value, reason = consume(read, size, info.format)
                result = value
                return value, reason
            end
            local committed = migrate(spec, info, convert, validate)
            return result, committed
        end
        local value = Snapshots.consume(spec, info, consume)
        spec.observed[key] = info
        return value, Snapshots.describe(info)
    end)
end

function Store:load(key)
    return self:load_into(key, function(read, size) return read(size) end)
end

function Store:save_from(key, produce)
    return locked(self, key, function(spec)
        return Publication.commit(spec, Snapshots.select(spec), produce)
    end)
end

function Store:save(key, bytes)
    return self:save_from(key, function(write) return write(bytes) end)
end

function Store:backup(key)
    return locked(self, key, function(spec)
        local info = current(spec)
        local bytes = spec.backend:read(info.name, Archive.export)
        if not bytes then Issue.raise("io", "Snapshot vanished during backup") end
        return bytes, Snapshots.describe(info)
    end)
end

local function restore(store, key, bytes, preflight)
    return locked(store, key, function(spec)
        local produce = Archive.producer(spec, bytes, preflight)
        return Publication.commit(spec, Snapshots.select(spec, true), produce, true)
    end)
end

function Store:restore(key, bytes)
    return restore(self, key, bytes)
end

function Store:restore_checked(key, bytes, preflight)
    if type(preflight) ~= "function" then return nil, Issue.new("invalid", "Supply a backup validator") end
    return restore(self, key, bytes, preflight)
end

-- Only the application can interpret or convert its old payload. Hold the
-- same lock across reading the source, conversion and verified publication.
function Store:migrate(key, from, convert)
    return locked(self, key, function(spec)
        if type(from) ~= "string" or from == spec.format then
            Issue.raise("format", "Supply a distinct source format")
        end
        local source = { backend = spec.backend, key = key, limit = spec.limit, format = from }
        local old = current(source)
        return migrate(spec, old, function(read, size, write)
            return write(Issue.callback(convert, read(size)))
        end)
    end)
end

local Memoria = { memory = require("memoria.backends.memory") }

function Memoria.open(options)
    assert(type(options) == "table", "Supply storage options")
    assert(not (options.backend and options.location), "Choose a backend or a directory")
    local format = options.format or ""
    local limit = options.max_bytes or 256 * 1024 * 1024
    assert(type(format) == "string" and #format <= 999, "Format must be a string of at most 999 bytes")
    assert(type(limit) == "number" and limit >= 0 and limit % 1 == 0 and limit < 2^53, "Invalid payload limit")
    local backend = options.backend or require("memoria.backends.files")(assert(options.location, "Supply a location"))
    return setmetatable({ backend = backend, observed = {}, format = format, limit = limit }, Store)
end

-- An independent observation prevents one handle's load from silently
-- authorizing another handle to replace a newer generation.
local function writer(store)
    return Memoria.open { backend = store.backend, format = store.format, max_bytes = store.limit }
end

function Store:record(key, codec)
    return require("memoria.records.record")(writer(self), key, codec)
end

function Store:group(key, codecs)
    return require("memoria.records.group")(writer(self), key, codecs)
end

return Memoria
