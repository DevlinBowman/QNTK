-- Store opaque bytes with a version, record identity and generation. Cover
-- all metadata and payload bytes with one checksum before trusting either.
local checksum = require("memoria.format.checksum")
local Transfer = require("memoria.format.transfer")
local Issue = require("memoria.issue")
local Envelope = {}
local magic = "Memoria/1\n"
local prefix, trailer = #magic + 21, 24
local maximum = 9007199254740991

local function header(spec, generation)
    if generation > maximum then Issue.raise("limit", "Generation exhausted") end
    local fields = ("%016.0f%02d%03d"):format(generation, #spec.key, #spec.format)
    return magic .. fields .. spec.key .. spec.format
end

local function metadata(spec, generation, size, digest)
    return { generation = generation, size = size, checksum = digest,
        offset = prefix + #spec.key + #spec.format, format = spec.format }
end

function Envelope.write(spec, generation, write, producer)
    local crc = checksum()
    local function append(bytes)
        crc(bytes)
        write(bytes)
    end
    append(header(spec, generation))
    local size = Transfer.produce(producer, append, spec.limit)
    append(("%016.0f"):format(size))
    local digest = crc()
    write(digest)
    return metadata(spec, generation, size, digest)
end

local function parse(read, length)
    if length < #magic then return end
    local signature = read(0, #magic)
    if signature ~= magic then
        if signature:match("^Memoria/") then Issue.raise("version", "Unknown Memoria envelope") end
        return
    end
    if length < prefix + trailer then return end
    local fields = read(#magic, 21)
    if not fields:match("^%d+$") then return end
    local generation = tonumber(fields:sub(1, 16))
    local keys, tags = tonumber(fields:sub(17, 18)), tonumber(fields:sub(19, 21))
    local offset = prefix + keys + tags
    if generation < 1 or generation > maximum or offset + trailer > length then return end
    local size = length - offset - trailer
    if read(length - trailer, 16) ~= ("%016.0f"):format(size) then return end
    return generation, keys, tags, size
end

-- A damaged slot permits fallback. Unsupported versions, backend failures
-- and valid data for a different key must never authorize replacement.
function Envelope.check(spec, read, length)
    local generation, keys, tags, size = parse(read, length)
    if not generation then return false end
    if size > spec.limit then Issue.raise("limit", "Saved payload exceeds configured byte limit") end
    local crc = checksum()
    Transfer.walk(read, 0, length - 8, crc)
    local digest = crc()
    if read(length - 8, 8) ~= digest then return false end
    local key = read(prefix, keys)
    if key ~= spec.key then Issue.raise("key", "Snapshot belongs to another record") end
    local format = tags > 0 and read(prefix + keys, tags) or ""
    return metadata({ key = key, format = format }, generation, size, digest)
end

return Envelope
