-- Frame one bound connection on an ordered byte stream. The application
-- supplies a bounded, non-executable plain-data codec and a connected peer.
local Stream = {}
local defaultLimit = 1024 * 1024

local function frame(codec, value, limit)
    local bytes, reason = codec.encode(value)
    if not bytes then return nil, reason end
    if #bytes == 0 or #bytes > limit then return nil, "invalid frame size" end
    return ("%08x"):format(#bytes) .. bytes
end

local function length(header, limit)
    if #header ~= 8 or header:find("[^0-9a-f]") then return nil, "invalid header" end
    local size = tonumber(header, 16)
    if size < 1 or size > limit then return nil, "invalid frame size" end
    return size
end

-- A LuaSocket-style stream must write the whole frame and read exactly n
-- bytes. Discard the stream on a partial transfer to avoid losing framing.
function Stream.client(socket, codec, maximum)
    local limit = maximum or defaultLimit
    local function fail(reason)
        socket:close()
        return nil, reason or "incomplete transfer"
    end
    return function(request)
        local bytes, problem = frame(codec, request, limit)
        if not bytes then return nil, problem end
        local sent, err = socket:send(bytes)
        if sent ~= #bytes then return fail(err) end
        local header, why = socket:receive(8)
        if not header then return fail(why) end
        local n, invalid = length(header, limit)
        if not n then return fail(invalid) end
        local data, failure = socket:receive(n)
        if not data or #data ~= n then return fail(failure) end
        return codec.decode(data)
    end
end

-- Accept partial headers, split bodies and multiple frames per callback.
-- On any error the caller must retire this peer and its parser.
function Stream.server(exchange, codec, write, maximum)
    local limit = maximum or defaultLimit
    local parts, remaining, body = {}, 8, false
    local function complete(data)
        if not body then
            local n, reason = length(data, limit)
            if not n then return nil, reason end
            remaining, body = n, true
            return true
        end
        remaining, body = 8, false
        local request, reason = codec.decode(data)
        if not request then return nil, reason end
        local ok, response, problem = pcall(exchange, request)
        if not ok then return nil, "request failed" end
        if not response then return nil, problem end
        local bytes, why = frame(codec, response, limit)
        if not bytes then return nil, why end
        return write(bytes)
    end
    return function(chunk)
        local offset = 1
        while offset <= #chunk do
            local n = math.min(remaining, #chunk - offset + 1)
            parts[#parts + 1] = chunk:sub(offset, offset + n - 1)
            offset, remaining = offset + n, remaining - n
            if remaining == 0 then
                local data = table.concat(parts)
                parts = {}
                local ok, reason = complete(data)
                if not ok then return nil, reason end
            end
        end
        return true
    end
end

return Stream
