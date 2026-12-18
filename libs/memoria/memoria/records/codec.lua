-- Adapt application encoders without learning the schema. Check both directions
-- so a successful save cannot knowingly publish an unreadable representation.
local Issue = require("memoria.issue")
local Codec = {}

local function run(codec, operation, value, name)
    local ok, result, reason = pcall(codec[operation], value)
    if not ok or result == nil then
        Issue.raise("codec", name .. " " .. operation .. " failed - " .. tostring(ok and reason or result))
    end
    return result
end

function Codec.check(codec)
    assert(type(codec) == "table" and type(codec.encode) == "function"
        and type(codec.decode) == "function", "Supply encode and decode functions")
end

function Codec.decode(codec, bytes, name)
    if type(bytes) ~= "string" then Issue.raise("codec", name .. " requires encoded bytes") end
    if codec.MAX_BYTES and #bytes > codec.MAX_BYTES then
        Issue.raise("limit", name .. " exceeds its codec limit")
    end
    return run(codec, "decode", bytes, name)
end

function Codec.encode(codec, value, name)
    local bytes = run(codec, "encode", value, name)
    Codec.decode(codec, bytes, name)
    return bytes
end

return Codec
