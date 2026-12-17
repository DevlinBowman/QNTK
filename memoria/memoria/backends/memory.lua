-- Provide a process-local backend for simulations and fault injection.
-- Reopening a store with the same instance models a new reader of the records.
local Issue = require("memoria.issue")
local Memory = {}
Memory.__index = Memory

function Memory:locked(key, operation)
    if self.active[key] then Issue.raise("busy", "Record is already in use") end
    self.active[key] = true
    local ok, value, detail = pcall(operation)
    self.active[key] = nil
    if not ok then error(value, 0) end
    return value, detail
end

function Memory:read(name, visit)
    local data = self.files[name]
    if not data then return nil end
    return visit(function(offset, n) return data:sub(offset + 1, offset + n) end, #data)
end

function Memory:write(name, produce)
    local blocks = {}
    local result = produce(function(bytes) blocks[#blocks + 1] = bytes end)
    self.files[name] = table.concat(blocks)
    return result
end

function Memory:publish(stage, target)
    self.files[target] = assert(self.files[stage])
    self.files[stage] = nil
    return true
end

function Memory:discard(stage)
    self.files[stage] = nil
end

return function()
    return setmetatable({ files = {}, active = {} }, Memory)
end
