-- Validate a record key and run one operation under the backend lock.
-- Normalize failures at this boundary so every operation reports the same key.
local Issue = require("memoria.issue")

return function(store, key, operation)
    if type(key) ~= "string" or #key > 80 or not key:match("^[a-z0-9][a-z0-9_-]*$") then
        return nil, Issue.new("key", "Use 1 to 80 lowercase letters, digits, underscores or hyphens, starting with a letter or digit")
    end
    local spec = { key = key, format = store.format, limit = store.limit,
        observed = store.observed, backend = store.backend }
    local ok, result, info = pcall(store.backend.locked, store.backend, key, function()
        return operation(spec)
    end)
    if ok then return result, info end
    local problem = Issue.wrap(result, "io")
    problem.key = key
    return nil, problem
end
