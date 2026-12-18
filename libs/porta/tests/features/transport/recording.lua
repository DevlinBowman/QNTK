-- Replay the same decisions and reject requests that diverge from the recording.
local Porta = require("porta")
local session = require("tests.support.session")
local fixture, check = session.fixture, session.check

local function recording()
    local host = fixture()
    local exchange, frames = Porta.record(host:bind("right"))
    local function play(client)
        local action = client:actions()[1]
        assert(client:submit(action))
        assert(client:view().count == 1)
    end
    play(Porta.connect(exchange))
    host:close()
    local player = Porta.replay(frames)
    play(player)
    check("end of recording", player:view())
    local divergent = Porta.replay(frames)
    check("unexpected recorded request", divergent:preview(divergent:actions()[1]))
end

recording()
