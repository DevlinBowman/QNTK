-- Select the latest intact copy under the record lock. Recovery may skip
-- damaged bytes but must never skip a valid, incompatible application format.
local Transfer = require("memoria.format.transfer")
local Envelope = require("memoria.format.envelope")
local Issue = require("memoria.issue")
local Snapshots = {}

function Snapshots.verify(spec, name)
    return spec.backend:read(name, function(read, length)
        return Envelope.check(spec, read, length)
    end)
end

function Snapshots.compatible(spec, info)
    if info.format ~= spec.format then
        Issue.raise("format", ("Saved format %q is incompatible with %q"):format(info.format, spec.format))
    end
end

function Snapshots.initialized(spec)
    return spec.backend:read(spec.key .. ".initialized", function() return true end)
end

function Snapshots.select(spec, repair, migrations)
    local best, damaged
    for _, suffix in ipairs { ".a", ".b" } do
        local name = spec.key .. suffix
        local info = Snapshots.verify(spec, name)
        if info == false then damaged = true end
        if info and best and info.generation == best.generation then
            Issue.raise("conflict", "Two copies claim the same generation")
        end
        if info and (not best or info.generation > best.generation) then
            info.name = name
            best = info
        end
    end
    if best then
        best.degraded = damaged or false
        if best.format ~= spec.format and migrations then
            local convert = rawget(migrations, best.format)
            if convert then return best, convert end
        end
        Snapshots.compatible(spec, best)
    elseif not repair and (damaged or Snapshots.initialized(spec)) then
        Issue.raise("corrupt", "Neither copy is usable")
    end
    return best
end

function Snapshots.consume(spec, info, consume)
    local value = spec.backend:read(info.name, function(read)
        return Transfer.consume(read, info, consume)
    end)
    if value == nil then Issue.raise("io", "Snapshot vanished during load") end
    return value
end

function Snapshots.describe(info)
    return { generation = info.generation, size = info.size, format = info.format,
        checksum = info.checksum, degraded = info.degraded or false }
end

function Snapshots.same(a, b)
    return a and b and a.generation == b.generation and a.size == b.size and a.checksum == b.checksum
end

return Snapshots
