-- Bind typed catalog handles to a host resource pool. Scopes replace
-- selected roles without duplicating the rest of their parent's resources.
local Catalog = require("forma.standard.assets.catalog")
local Native = require("forma.standard.assets.resources.native")
local Pool = require("forma.standard.assets.resources.pool")

local function slotFor(scope, asset)
    local slot = scope.slots[asset]
    if not slot and scope.parent then return slotFor(scope.parent, asset) end
    if not slot then
        local data = assert(scope.read(asset), "expected asset reference")
        slot = { source = data, revision = 1, watchers = {} }
        scope.slots[asset] = slot
    end
    return slot
end

local function loans(F)
    local methods = {}
    local wrap, read = F.record("Forma resource borrow", methods)
    local function live(self)
        return assert(read(self).slot, "released resource")
    end
    function methods:get()
        local slot = live(self)
        if slot.entry then return slot.entry.object end
        return nil, slot.reason
    end
    function methods:dimensions()
        local slot = live(self)
        local f = slot.actual.frames
        if f then return f.width, f.height end
        return slot.entry.w, slot.entry.h
    end
    function methods:quad(index)
        local slot = live(self)
        return Native.quad(read(self).pool, slot.entry, slot.actual, index)
    end
    function methods:trim_offset(index)
        local f=live(self).actual.frames
        local r=f and f.regions and f.regions[index]
        if r then return r.offset_x,r.offset_y end
        return 0,0
    end
    function methods:slice(x,y,w,h)
        return Native.slice(read(self).pool,live(self).entry,x,y,w,h)
    end
    function methods:revision() return live(self).revision end
    function methods:release()
        local watcher = read(self)
        local pool, slot = watcher.pool, watcher.slot
        if not slot then return false end
        slot.watchers[watcher] = nil
        pool.stats.borrows = pool.stats.borrows - 1
        if not next(slot.watchers) then Pool.drop(pool, slot) end
        for key in pairs(watcher) do watcher[key] = nil end
        return true
    end
    return wrap
end

local function overrides(scope, items)
    local child = { parent = scope, pool = scope.pool, read = scope.read, slots = {} }
    for original, target in pairs(items) do
        local a, b = scope.read(original), scope.read(target)
        assert(a and b and Catalog.compatible(a, b), "incompatible asset override")
        child.slots[original] = { source = b, revision = 1, watchers = {} }
    end
    return child
end

local function report(scope, asset)
    local slot = slotFor(scope, asset)
    local entry = slot.entry
    local count = 0
    for _ in pairs(slot.watchers) do count = count + 1 end
    return {
        name = scope.read(asset).name, source = slot.source.name,
        resolved = slot.actual and slot.actual.name, kind = slot.source.kind,
        revision = slot.revision, consumers = count, reason = slot.reason,
        managed = entry ~= nil and entry.owned, bytes = entry and entry.bytes or 0,
    }
end

local function installChanges(methods, read)
    function methods:replace(asset, replacement, expected)
        local scope = read(self)
        assert(not scope.parent or scope.slots[asset], "replace an inherited asset at its owner")
        local slot = slotFor(scope, asset)
        assert(not expected or expected == slot.revision, "stale asset revision")
        local data = scope.read(replacement)
        assert(data and Catalog.compatible(slot.source, data), "incompatible asset replacement")
        Pool.change(scope.pool, { [slot] = data }, data == slot.source and "reload" or "replace")
        if not next(slot.watchers) then Pool.drop(scope.pool, slot) end
        return slot.revision
    end
    function methods:reset()
        local scope = read(self)
        assert(not scope.parent, "reset the root manager")
        local changes = {}
        for slot in pairs(scope.pool.active) do changes[slot] = slot.source end
        Pool.change(scope.pool, changes, "reset")
    end
end

return function(F)
    local resolve = Catalog.install(F)
    local methods = {}
    local wrap, read = F.record("Forma resources", methods)
    local loan = loans(F)
    function F.resources(options)
        return wrap { pool = Pool.new(options or {}), read = resolve, slots = setmetatable({}, { __mode = "k" }) }
    end
    function methods:scope(items) return wrap(overrides(read(self), items)) end
    function methods:borrow(asset, changed, busy)
        local scope = read(self)
        local slot, pool = slotFor(scope, asset), scope.pool
        if not changed then
            slot = { source = slot.source, revision = slot.revision, watchers = {}, pinned = true }
        end
        if not slot.ready then Pool.change(pool, { [slot] = slot.source }, "initial") end
        local watcher = { pool = pool, slot = slot, changed = changed, busy = busy }
        slot.watchers[watcher] = true
        if not slot.pinned then pool.active[slot] = true end
        pool.stats.borrows = pool.stats.borrows + 1
        return loan(watcher)
    end
    function methods:stats()
        local stats = {}
        for k, v in pairs(read(self).pool.stats) do stats[k] = v end
        return stats
    end
    function methods:explain(asset) return report(read(self), asset) end
    function methods:trim() Pool.trim(read(self).pool, 0) end
    function methods:revision(asset) return slotFor(read(self), asset).revision end
    installChanges(methods, read)
end
