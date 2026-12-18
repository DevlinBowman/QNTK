-- Give client and authority tests a local provider, two seats and a
-- spectator. Check failures against the public participant contract.
local Porta = require("porta")
local game = require("tests.support.provider")

local function fixture()
    local provider, counts = game()
    local host = Porta.create { provider = provider, players = {
        left = Porta.human(), right = Porta.human(), public = Porta.spectator() } }
    return host, counts
end

local function check(expected, result, reason)
    assert(not result and reason == expected, tostring(reason) .. " instead of " .. expected)
end

return { fixture = fixture, check = check }
