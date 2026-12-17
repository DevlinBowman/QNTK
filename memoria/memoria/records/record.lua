-- Bind an application codec to a single key. Reject an undecodable backup
-- before it can displace the current generation.
local Codec = require("memoria.records.codec")

return function(store, key, codec)
    Codec.check(codec)
    local record = {}
    local function decode(read, size)
        return { value = Codec.decode(codec, read(size), key) }
    end
    function record:observe()
        return store:observe(key)
    end
    function record:load()
        local data, info = store:load_into(key, decode)
        if not data then return nil, info end
        return data.value, info
    end
    function record:save(value)
        return store:save_from(key, function(write)
            return write(Codec.encode(codec, value, key))
        end)
    end
    function record:backup()
        return store:backup(key)
    end
    function record:restore(bytes)
        return store:restore_checked(key, bytes, decode)
    end
    return record
end
