-- Test discovery timing and isolation with opaque in-memory datagram IDs.
local Discovery = require("porta.network.lan.discovery")
local Data = require("porta.data")
local records, Codec = {}, {}
function Codec.encode(value)
    records[#records + 1] = Data.copy(value)
    return tostring(#records)
end
function Codec.decode(id)
    return Data.copy(records[tonumber(id)])
end
local now, sent, packets, closed = 0, {}, {}, 0
local function clock() return now end
local function close() closed = closed + 1 end
local function enqueue(bytes, host)
    packets[#packets + 1] = { bytes = bytes, host = host or "one" }
end
local function receive()
    local packet = table.remove(packets, 1)
    if not packet then return false end
    return packet.bytes, { host = packet.host }
end
local service = Discovery.announce {
    id = "demo", name = "Local", capacity = 4, port = 4321, roster = { "hidden" },
    clock = clock, codec = Codec, close = close,
    send = function(bytes) sent[#sent + 1] = bytes; return true end,
}
local browser = Discovery.browse {
    clock = clock, codec = Codec, close = close, receive = receive, batch = 2, limit = 2,
}
assert(not service:update(5))
assert(service:update(1) and service:update(2) == false and #sent == 1)
local public = assert(Codec.decode(sent[1]))
assert(public.players == 1 and not public.roster and not public.host)
enqueue("broken")
enqueue(("x"):rep(1025))
public.players = 5
enqueue(assert(Codec.encode(public)))
public.players, public.protocol = 2, "unknown"
enqueue(assert(Codec.encode(public)))
public.protocol, public.host, public.roster = "porta.lan.1", "fake", { "ignored" }
enqueue(assert(Codec.encode(public)))
enqueue(sent[1], "two")
assert(browser:update() and #browser:servers() == 0 and #packets == 4)
assert(browser:update() and #browser:servers() == 0)
assert(browser:update())
local rows = browser:servers()
assert(#rows == 2 and rows[1].host == "one" and not rows[1].roster and rows[2].host == "two")
rows[1].name = "changed"
assert(browser:servers()[1].name == "Local")
now = 2
assert(service:update(4) and #sent == 2)
enqueue(sent[2])
enqueue(sent[2], "three")
assert(browser:update() and #browser:servers() == 2 and browser:servers()[1].players == 4)
now = 7
assert(browser:update() and #browser:servers() == 1 and browser:servers()[1].host == "one")
now = 9
assert(browser:update() and #browser:servers() == 0)
for _ = 1, 2 do service:close(); browser:close() end
assert(closed == 2 and not browser:update() and not service:update(0))
print("Discovery cadence, source address, public fields, limits, refresh and expiry passed")
