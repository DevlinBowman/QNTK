-- Keep immutable Lua handles separate from their records. Each family can recognize
-- its own handles without exposing mutable definitions or instance storage.
local Handles = {}

local function immutable()
    error("Forma handles are read-only", 2)
end

function Handles.family(name, methods, call)
    local records = setmetatable({}, { __mode = "k" })
    local meta = {
        __index = methods,
        __call = call,
        __newindex = immutable,
        __metatable = name,
    }

    local function wrap(record)
        local handle = setmetatable({}, meta)
        records[handle] = record
        return handle
    end

    local function read(handle)
        return records[handle]
    end

    return wrap, read
end

return Handles
