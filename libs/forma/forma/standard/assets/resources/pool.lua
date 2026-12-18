-- Share realizations across scopes and stage replacement before publishing.
-- Live borrowers observe a revision together. Unused entries alone are evictable.
local Native = require("forma.standard.assets.resources.native")
local Pool = {}

function Pool.new(options)
    local budget = options.budget or 0
    assert(type(budget) == "number" and budget >= 0, "invalid image byte budget")
    return { graphics = options.graphics or love and love.graphics, audio = options.audio or love and love.audio,
        budget = budget, cache = {}, entries = {}, active = {}, tick = 0,
        stats = { loads = 0, hits = 0, borrows = 0, releases = 0, quads = 0, bytes = 0,
            peak_bytes = 0, entries = 0, failures = 0, fallbacks = 0 } }
end

local function remove(pool, entry)
    if pool.cache[entry.key] == entry then pool.cache[entry.key] = nil end
    pool.entries[entry] = nil
    pool.stats.bytes = pool.stats.bytes - entry.bytes
    pool.stats.entries = pool.stats.entries - 1
    Native.release(pool, entry)
end

function Pool.trim(pool, budget)
    local candidates = {}
    for entry in pairs(pool.entries) do
        if entry.refs == 0 then
            if budget == 0 or not entry.owned or entry.bytes == 0 or pool.cache[entry.key] ~= entry then
                remove(pool, entry)
            else
                candidates[#candidates + 1] = entry
            end
        end
    end
    if pool.stats.bytes <= budget then return end
    table.sort(candidates, function(a, b) return a.used < b.used end)
    for _, entry in ipairs(candidates) do
        if pool.stats.bytes <= budget then break end
        remove(pool, entry)
    end
end

local function stage(pool, data, cache)
    local entry = Native.obtain(pool, data, cache)
    Native.validate(entry, data)
    return entry
end

local function resolve(pool, data, cache)
    local ok, entry = pcall(stage, pool, data, cache)
    if ok then return entry, data end
    pool.stats.failures = pool.stats.failures + 1
    if data.fallback then
        pool.stats.fallbacks = pool.stats.fallbacks + 1
        return resolve(pool, data.fallback, cache)
    end
    if data.kind == "shader" and data.source.optional then return nil, data, tostring(entry) end
    error(data.name .. " unavailable: " .. tostring(entry), 0)
end

local function prepare(pool, slot, data, staged)
    for watcher in pairs(slot.watchers) do
        if watcher.busy then assert(not watcher.busy(), "asset change during evaluation") end
    end
    local entry, actual, reason = resolve(pool, data, staged)
    if slot.entry and not entry then error(reason, 0) end
    return { entry = entry, actual = actual, source = data, reason = reason }
end

local function retain(pool, entry)
    if not entry then return end
    if not pool.entries[entry] then
        pool.entries[entry] = true
        pool.cache[entry.key] = entry
        local stats = pool.stats
        stats.entries, stats.bytes = stats.entries + 1, stats.bytes + entry.bytes
        stats.peak_bytes = math.max(stats.bytes, stats.peak_bytes)
    end
    pool.tick = pool.tick + 1
    entry.used, entry.refs = pool.tick, entry.refs + 1
end

local function size(entry, data)
    if data.frames then return data.frames.width, data.frames.height end
    if entry then return entry.w, entry.h end
end

local function publish(pool, slot, nextValue)
    local old, entry = slot.entry, nextValue.entry
    local w, h = size(old, slot.actual or slot.source)
    local nw, nh = size(entry, nextValue.actual)
    local metrics = w ~= nw or h ~= nh or slot.source.kind == "font"
    retain(pool, entry)
    if old then old.refs = old.refs - 1 end
    slot.entry, slot.actual, slot.source = entry, nextValue.actual, nextValue.source
    slot.reason, slot.ready = nextValue.reason, true
    return metrics
end

local function transaction(pool, changes, staged)
    local pending = {}
    for slot, data in pairs(changes) do pending[slot] = prepare(pool, slot, data, staged) end
    return pending
end

local function staging(pool, changes, mode)
    if mode == "reset" then return {} end
    local skipped
    if mode == "reload" then
        local slot = next(changes)
        if slot.entry and slot.entry.owned then skipped = slot.entry.key end
    end
    return setmetatable({}, { __index = function(_, key)
        if key ~= skipped then return pool.cache[key] end
    end })
end

function Pool.change(pool, changes, mode)
    local staged = staging(pool, changes, mode)
    local ok, result = pcall(transaction, pool, changes, staged)
    local used = {}
    if ok then
        for _, value in pairs(result) do
            if value.entry then used[value.entry] = true end
        end
    end
    for _, entry in pairs(staged) do
        if not used[entry] then Native.release(pool, entry) end
    end
    if not ok then error(result, 0) end
    local reset = mode == "reset" and {} or nil
    for slot, value in pairs(result) do
        value.metrics = publish(pool, slot, value)
        if mode ~= "initial" then slot.revision = slot.revision + 1 end
    end
    for slot, value in pairs(result) do
        for watcher in pairs(slot.watchers) do
            if watcher.changed then watcher.changed(value.metrics, reset) end
        end
    end
    if mode ~= "initial" or pool.budget > 0 and pool.stats.bytes > pool.budget then
        Pool.trim(pool, mode == "reset" and 0 or pool.budget)
    end
end

function Pool.drop(pool, slot)
    pool.active[slot] = nil
    local entry = slot.entry
    slot.entry, slot.ready, slot.actual = nil, nil, nil
    if not entry then return end
    entry.refs = entry.refs - 1
    if entry.refs > 0 then return end
    if pool.budget == 0 then remove(pool, entry)
    else Pool.trim(pool, pool.budget) end
end

return Pool
