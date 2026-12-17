-- Export one verified envelope and import it as a new local generation.
-- An archive can carry data between backends but cannot rename or rewind a record.
local Envelope = require("memoria.format.envelope")
local Issue = require("memoria.issue")
local Snapshots = require("memoria.storage.snapshots")
local Transfer = require("memoria.format.transfer")
local Archive = {}

function Archive.export(read, size)
    return read(0, size)
end

function Archive.producer(spec, bytes, preflight)
    if type(bytes) ~= "string" then Issue.raise("invalid", "Expected a backup string") end
    local function read(offset, count) return bytes:sub(offset + 1, offset + count) end
    local info = Envelope.check(spec, read, #bytes)
    if not info then Issue.raise("corrupt", "Invalid backup") end
    Snapshots.compatible(spec, info)
    if preflight then Transfer.consume(read, info, preflight) end
    return function(write)
        Transfer.walk(read, info.offset, info.size, write)
        return info.size
    end
end

return Archive
