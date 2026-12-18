-- Bound shared preparation by entry count and index by the first input.
-- The cache retains pure results, never a mounted visit or an action.
local Cache = {}

local function matches(entry, ...)
    if entry.count ~= select("#", ...) then return false end
    for i = 1, entry.count do
        if entry[i] ~= select(i, ...) then return false end
    end
    return true
end

function Cache.new(limit)
    local buckets, ring, cursor = {}, {}, 1
    local function lookup(first, ...)
        local bucket = buckets[first]
        if bucket then
            for entry in pairs(bucket) do
                if matches(entry, ...) then return entry.value end
            end
        end
    end
    local function save(value, first, ...)
        local old = ring[cursor]
        if old then
            local bucket = buckets[old.first]
            bucket[old] = nil
            if not next(bucket) then buckets[old.first] = nil end
        end
        local entry = { ... }
        entry.first, entry.value, entry.count = first, value, select("#", ...)
        buckets[first] = buckets[first] or {}
        buckets[first][entry] = true
        ring[cursor] = entry
        cursor = cursor % limit + 1
        return value
    end
    return lookup, save
end

return Cache
