-- Check seat handoff, pause and binding revocation on the live authority.
local Porta = require("porta")
local session = require("tests.support.session")
local fixture, check = session.fixture, session.check

local function lifecycle()
    local host, counts = fixture()
    local previous = host:client("left")
    local old = previous:page()
    host:replace("left", Porta.bot(function(page) return page.rows[1] end))
    check("closed", old:submit(old.rows[1]))
    host:pause()
    check("paused", host:client("right"):page():submit { route = "right/0" })
    assert(host:advance() == false and counts.revision == 0)
    host:resume()
    assert(host:advance().revision == 1)
    host:replace("left", Porta.human())
    assert(host:advance() == false)
    local bound = host:bind("left")
    assert(host:client("left"):view().count == 1)
    check("disconnected", bound { kind = "read", id = 1, version = 1 })
    host:close()
end

lifecycle()
