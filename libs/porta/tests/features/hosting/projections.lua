-- Use the fixture's changing revision to check baseline isolation,
-- checkpoint cadence and repair across interruptions.
local Data = require("porta.data")
local Patch = {}
function Patch.diff(before, after)
    assert(before.state.view.seat == after.state.view.seat)
    return { revision = before.state.revision, next = Data.copy(after) }
end
function Patch.apply(base, change)
    assert(base.state.revision == change.revision)
    return Data.copy(change.next)
end
local Porta = require("porta")
local provider, counts = require("tests.support.provider")()
local host = Porta.create { provider = provider, patch = Patch,
    policy = { checkpoint = 2, reconnect = { grace = 10 } },
    players = { Porta.human(), Porta.bot(function(page) return page.rows[1] end) } }
local exchange, _, socket = host:bind(1)
local replies, corrupt, refused = {}, false, false
local function deliver(request)
    local reply = exchange(request)
    replies[#replies + 1] = reply
    if refused then reply.reason, refused = "checkpoint required", false end
    if corrupt then reply.base, corrupt = -1, false end
    return reply
end
local remote = Porta.remote(deliver, { patch = Patch })
local player = remote.client
local first = player:view()
first.seat = "other"
assert(host:advance() and player:view().seat == 1)
assert(replies[1].value and replies[2].patch and not replies[2].value)
assert(host:advance() and player:view().count == 2)
assert(replies[3].value and not replies[3].patch)
corrupt = true
assert(host:advance() and player:view().count == 3)
assert(replies[4].patch and replies[5].value and not replies[5].patch)
assert(socket:disconnect() and remote:disconnect() and host:advance())
exchange = assert(socket:reconnect())
assert(remote:recover(deliver).status == "current")
assert(replies[6].value and not replies[6].patch)
assert(player:view().count == 4 and #replies == 6)
assert(player:submit(player:actions()[1]) and counts.revision == 5)
assert(player:view().count == 5 and replies[#replies].patch)
-- An unusable result from the codec needs the same single full read as a bad base.
local count = #replies
local apply = Patch.apply
Patch.apply = function() return {} end
local repaired = assert(player:view())
assert(repaired.count == 5)
assert(#replies == count + 2 and replies[count + 1].patch and replies[count + 2].value)
Patch.apply = apply

-- A server diagnostic cannot instruct the client to retry a read.
refused = true
local value, reason = player:view()
assert(not value and reason == "checkpoint required" and #replies == count + 3)
remote:close()
host:close()
print("Projection patches, periodic checkpoints, drift repair and fresh recovery passed")
