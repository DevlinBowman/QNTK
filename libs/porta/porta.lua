-- Compose an authority or connect a player. Only the optional Strata
-- provider loads engine code, and clients need no rules or graphics runtime.
local recording = require("porta.transport.recording")
local Porta = {
    connect = require("porta.client"),
    controls = require("porta.client.decisions.controls"),
    scope = require("porta.client.scope"),
    record = recording.record,
}

function Porta.rooms(options)
    return require("porta.rooms")(Porta, options)
end

function Porta.remote(exchange, options)
    return require("porta.client.remote")(exchange, options)
end

function Porta.strata(game)
    return require("porta.providers.strata")(game)
end

function Porta.create(options)
    local session = require("porta.authority.session")
    assert(not (options.provider and options.game), "supply either provider or game")
    local provider = options.provider or Porta.strata(assert(options.game, "supply a game"))
    return session(provider, assert(options.players, "supply participants"), options)
end

function Porta.human(options)
    return { kind = "human", fallback = options and options.fallback }
end
function Porta.spectator() return { kind = "spectator" } end
function Porta.bot(choose)
    assert(type(choose) == "function", "supply a controller")
    return { kind = "bot", choose = choose }
end

function Porta.replay(events)
    local exchange, advance = recording.replay(events)
    local client = Porta.connect(exchange)
    client.advance = advance
    return client
end

return Porta
