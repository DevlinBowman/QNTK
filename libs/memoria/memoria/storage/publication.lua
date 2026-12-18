-- Stage and verify the complete next generation before replacing the older
-- copy. A lost acknowledgement requires a read before any subsequent save.
local Envelope = require("memoria.format.envelope")
local Issue = require("memoria.issue")
local Snapshots = require("memoria.storage.snapshots")
local Publication = {}

local function admit(spec, current, restoring)
    local seen = spec.observed[spec.key]
    if seen == "uncertain" then Issue.raise("uncertain", "Load this record before writing again") end
    if current and seen == nil and not restoring then
        Issue.raise("unread", "Load the existing record before replacing it")
    end
    if seen == nil or not current and (seen == false or restoring) then return end
    if not Snapshots.same(seen, current) then
        Issue.raise("stale", "The saved record changed. Load it again")
    end
end

local function stage(spec, name, generation, producer)
    local expected = spec.backend:write(name, function(append)
        return Envelope.write(spec, generation, append, producer)
    end)
    local verified = Snapshots.verify(spec, name)
    if not Snapshots.same(expected, verified) then
        Issue.raise("verification", "Staged bytes differ from the proposed save")
    end
    return verified
end

local function publish(spec, pending, target, verified)
    local function install()
        local backend = spec.backend
        if backend:publish(pending, target) ~= true then return false end
        if Snapshots.initialized(spec) then return true end
        -- Only acknowledge the first save once subsequent readers can
        -- distinguish loss of both slots from a genuinely unused key.
        backend:write(pending, function(append)
            append("Memoria/1")
            return true
        end)
        return backend:publish(pending, spec.key .. ".initialized")
    end
    local ok, accepted = pcall(install)
    if not ok or accepted ~= true then
        spec.observed[spec.key] = "uncertain"
        Issue.raise("uncertain", "Publication could not be confirmed. Load before retrying")
    end
    verified.name = target
    spec.observed[spec.key] = verified
    return Snapshots.describe(verified)
end

function Publication.commit(spec, current, producer, restoring, validate)
    admit(spec, current, restoring)
    local pending = spec.key .. ".pending"
    local target = spec.key .. (current and current.name == spec.key .. ".a" and ".b" or ".a")
    local generation = current and current.generation + 1 or 1
    local function perform()
        local verified = stage(spec, pending, generation, producer)
        if validate then
            verified.name = pending
            Snapshots.consume(spec, verified, validate)
        end
        return publish(spec, pending, target, verified)
    end
    local ok, result = pcall(perform)
    if not ok then
        pcall(spec.backend.discard, spec.backend, pending)
        error(result, 0)
    end
    return result
end

return Publication
