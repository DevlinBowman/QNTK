-- Carry a stable failure code across backend and callback boundaries.
-- Only the public operation attaches a logical key to the diagnostic.
local Issue = {}

function Issue:__tostring()
    local name = self.key and (" [" .. self.key .. "]") or ""
    return self.code .. name .. " - " .. self.message
end

function Issue.new(code, message)
    return setmetatable({ code = code, message = tostring(message) }, Issue)
end

function Issue.raise(code, message)
    error(Issue.new(code, message), 0)
end

function Issue.wrap(value, fallback)
    if getmetatable(value) == Issue then return value end
    return Issue.new(fallback, value)
end

function Issue.callback(fn, ...)
    local ok, value, reason = pcall(fn, ...)
    if not ok then error(Issue.wrap(value, "callback"), 0) end
    if value == nil or value == false then
        Issue.raise("callback", reason or "Transfer was not accepted")
    end
    return value
end

return Issue
