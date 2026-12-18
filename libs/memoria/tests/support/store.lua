-- Open independently observed stores on the same test backend and check
-- the public error contract at each failure boundary.
local Memoria = require("memoria")
local function open(backend, format, limit)
    return Memoria.open { backend = backend, format = format, max_bytes = limit }
end

local function expect(code, value, issue)
    assert(value == nil and issue and issue.code == code, "Expected " .. code .. ", got " .. tostring(issue))
    assert(tostring(issue):find(code, 1, true))
end

return { open = open, expect = expect }
