# Network and LAN adapters

[Porta](../README.md) · [Sessions and rooms](hosting.md) · [Network exports](../porta/network.lua)

The application supplies admitted peers, channels, a clock and a lobby. Porta moves each participant between lobby and play, forwards changes and manages the lifetime of a seat. The library opens no sockets on import.

## Carry decisions on a channel

An admitted channel supplies `send(message)`, `poll()`, `flush()` and `close()`. Return a list of messages from `poll()`, including an empty list when idle. A failure returns `nil, reason`. Provide `pending()` for queued writes when an explicit leave must drain before closure.

```lua
local Network = require("porta.network")
local link = Network.client(channel, { clock = monotonicSeconds, wait = waitForIO })
local participant = Network.participant(link, {
    status = function(event, client)
        screen:setClient(client)
    end,
})
```

Call `participant:update()` from the connection loop. The [participant](../porta/network/lan/participant.lua) creates a client on entry to play and retires it on return to the lobby. Close with `leave()` for a deliberate departure. For an interrupted match, establish another admitted link and pass it to `participant:recover(link)`. The original host must still hold that seat. See [recovery policy](hosting.md).

The [link](../porta/network/client.lua) serves one request at a time. It queues change and status messages during an exchange and delivers them on update. The [server](../porta/network/server.lua) binds each peer to a seat and handles heartbeat messages.

## Run a host

Use `Network.worker(options)` when the application supplies its own worker loop. Call `worker:tick()` and finish with `worker:close()`, or use `worker:run(stopping, wait)`. See the [worker](../porta/network/lan/worker.lua) and [host](../porta/network/lan/host.lua) for the callback contracts.

| Input | Responsibility |
| --- | --- |
| `capacity`, `rooms(status)` | Bound peer count and return a [room pool](hosting.md#host-several-games) that forwards status. |
| `lobby(rooms, capacity)` | Return a roster implementing admit, remove, assign, unseat, assigned, started and roster. Assigned members carry an ID, seat and loadout. |
| `nextPeer()` | Return false when idle, a failure pair, or an admitted record with id, channel and member. Set returning for an approved rejoin. |
| `command()` | Return a trusted local assign, unseat or start instruction, or nil. |
| `report(reason)`, optional `publish(roster)` | Report a failure or publish a detached roster. |

The worker checks at most eight admissions and eight commands per tick. A [staged start](../porta/network/lan/start.lua) releases partial bindings on failure. The application owns the transport and decides which member a connection represents.

## Discover hosts

`Network.discovery.announce` takes a clock, codec, send callback, public id, name, port and capacity. Call `update(players)` to advertise occupancy. A browser created with `Network.discovery.browse` takes a clock, codec and receive callback. Call `update()` before reading `servers()`.

The [discovery test](../tests/features/network/discovery.lua) demonstrates cadence, invalid packets, source addresses, bounded intake and expiry without a network. Discovery supplies presence only. Joining a game still requires admission.
