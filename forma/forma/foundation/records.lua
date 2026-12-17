-- A publisher can retain private data behind immutable handles. Geometry
-- can share these handles without exposing or copying the publisher's data.
local Handles = require("forma.foundation.handles")
local records = setmetatable({}, { __mode = "k" })
local Records = {}

function Records.family(name, methods, call)
    local wrap, read = Handles.family(name, methods, call)
    return function(data, report)
        local handle = wrap(data)
        assert(report == nil or type(report) == "table", "expected a measurement report")
        records[handle] = report or true
        return handle
    end, read
end

function Records.is(value)
    return records[value] ~= nil
end

function Records.report(value)
    local report = records[value]
    if type(report) == "table" then return report end
    return value
end

return Records
