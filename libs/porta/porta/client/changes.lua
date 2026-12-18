-- Keep invalidation scoped to one connection. A delayed notice can retire a
-- decision, but only a read can establish the next usable page.
local Data = require("porta.data")
local Changes = {}
Changes.__index = Changes

function Changes.new(diagnostic)
    return setmetatable({ listeners = {}, diagnostic = diagnostic }, Changes)
end

function Changes:watch(callback)
    assert(type(callback) == "function", "supply a change listener")
    local entry = { callback = callback }
    self.listeners[entry] = true
    return function()
        self.listeners[entry], entry.callback = nil, nil
    end
end

function Changes:publish(reason, recovery)
    self.publishing = true
    local batch = {}
    for entry in pairs(self.listeners) do batch[#batch + 1] = entry end
    for _, entry in ipairs(batch) do
        if entry.callback then
            local ok, problem = pcall(entry.callback, reason, Data.copy(recovery))
            if not ok and self.diagnostic then pcall(self.diagnostic, "watch", problem) end
        end
    end
    self.publishing = nil
end

function Changes:close()
    self:publish("closed")
    for entry in pairs(self.listeners) do entry.callback = nil end
    self.listeners, self.diagnostic = {}, nil
end

function Changes.validGeneration(value)
    return type(value) == "number" and value >= 1 and value % 1 == 0
end

return Changes
