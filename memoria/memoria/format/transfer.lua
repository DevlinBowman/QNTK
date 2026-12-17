-- Bound both directions of a synchronous transfer. Consumers receive exact
-- lengths and cannot accidentally read the envelope or use a retired file.
local Issue = require("memoria.issue")
local Transfer = {}
local block = 65536

function Transfer.walk(read, start, length, visit)
    local offset = 0
    while offset < length do
        local n = math.min(block, length - offset)
        local bytes = read(start + offset, n)
        if not bytes or #bytes ~= n then Issue.raise("io", "Incomplete read") end
        visit(bytes)
        offset = offset + n
    end
end

function Transfer.consume(read, info, consumer)
    local cursor = 0
    local function take(n)
        if type(n) ~= "number" or n < 0 or n % 1 ~= 0 or n > info.size - cursor then
            Issue.raise("length", "Read outside the saved payload")
        end
        if n == 0 then return "" end
        local bytes = read(info.offset + cursor, n)
        if not bytes or #bytes ~= n then Issue.raise("io", "Incomplete payload read") end
        cursor = cursor + n
        return bytes
    end
    local result = Issue.callback(consumer, take, info.size)
    if cursor ~= info.size then Issue.raise("length", "Consumer left unread bytes") end
    return result
end

function Transfer.produce(producer, append, limit)
    local total, incomplete = 0, false
    local function put(bytes)
        if incomplete then Issue.raise("invalid", "Previous write failed") end
        incomplete = true
        if type(bytes) ~= "string" then Issue.raise("invalid", "Expected binary string") end
        if #bytes > limit - total then Issue.raise("limit", "Payload exceeds configured byte limit") end
        append(bytes)
        total, incomplete = total + #bytes, false
        return true
    end
    local count = Issue.callback(producer, put)
    if incomplete then Issue.raise("invalid", "Producer ignored a failed write") end
    if count ~= true and count ~= total then Issue.raise("length", "Producer byte count disagrees") end
    return total
end

return Transfer
