-- Observe the declared participant through reads, handoff and revocation
-- without causing gameplay, polling a provider or exposing a decision.
local Porta = require("porta")
local provider, counts = require("tests.support.provider")()
local host = Porta.create { provider = provider, players = {
    left = Porta.human(), right = Porta.bot(function(page) return page.rows[1] end),
    audience = Porta.spectator(),
} }
local first = host:inspect()
assert(first.generation == 1 and not first.closed and not first.paused)
assert(first.participants.right.kind == "bot" and first.participants.audience.kind == "spectator")
assert(not first.participants.left.connection and counts.reads == 0)
local left = host:client("left")
local row = left:actions()[1]
local opened = host:inspect().participants.left.connection
assert(opened.revision == 0 and not opened.view and not opened.routes)
assert(left:submit(row))
local committed = host:inspect()
local connection = committed.participants.left.connection
assert(connection.binding == opened.binding and not connection.revision)
assert(connection.lastSubmission.revision == 0 and connection.lastSubmission.generation == 1)
assert(committed.generation == 2 and not connection.lastSubmission.input)
connection.lastSubmission.id = 100
assert(host:inspect().participants.left.connection.lastSubmission.id ~= 100)
assert(counts.reads == 1 and counts.revision == 1)
local rebind
left:watch(function(reason)
    if reason == "closed" then rebind = { host:client("left") } end
end)
host:replace("left", Porta.bot(function(page) return page.rows[1] end))
assert(not rebind[1] and rebind[2] == "disconnecting")
local replacement = host:inspect().participants.left
assert(replacement.kind == "bot" and not replacement.connection)
assert(not pcall(host.replace, host, "audience", Porta.human()))
host:pause()
assert(host:inspect().paused)
host:resume()
assert(host:advance())
local bot = host:inspect().participants.left.connection
assert(bot.binding ~= opened.binding and bot.lastSubmission.revision == 1)
assert(first.participants.left.kind == "human" and first.generation == 1)
host:close()
assert(host:inspect().closed and not next(host:inspect().participants))
print("Porta participant inspection, retained submission identity and replacement passed")
