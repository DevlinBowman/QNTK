# Hosting and recovery

A session owns a running game. A room provides a place to meet before and after a game. An admitted participant can change transports without changing seats or losing the outcome of an accepted move.

## Declare the session policy

```lua
local Porta = require("porta")
local host = Porta.create {
    game = game,
    players = { Porta.human(), Porta.human() },
    policy = {
        reconnect = { grace = 30, during = "continue", expiry = "close" },
        leave = "close",
        heartbeat = { interval = 30, timeout = 90 },
        requests = { limit = 60, window = 1 },
    },
    status = handleStatus,
    clock = monotonicSeconds,
}
```

Times are in seconds. The request limit above is illustrative. The default clock uses `os.time` with backward steps clamped. Supply a monotonic clock for finer timing. Call `host:update()` regularly, including while paused. It handles liveness and expiry. The application still chooses when to advance a bot.

| Designation | Behavior |
| --- | --- |
| No reconnect policy | A lost remote transport follows the leave policy. Local clients have no silence timeout. |
| `reconnect.grace` | Reserve the existing seat for this many seconds. Reconnection at the deadline is too late, even before the next update. |
| `reconnect.during` | `"continue"` by default. With `"pause"`, wait for all reserved players. Spectators never pause play. Manual pauses survive reconnection. |
| `reconnect.expiry` | A standalone session closes by default. Choose `"release"` to free just the seat. |
| `leave` | Explicit leave skips grace. Defaults to `"release"`. A spectator leaving never closes a match. |
| `Porta.human { fallback = Porta.bot(choose) }` | This seat switches to the designated bot on leave or expiry. During grace the human retains the seat. Use `host:replace` for a deliberate later handoff. |
| `heartbeat` | Emit a `ping` status after inactivity and at each further interval. A silent transport disconnects at timeout. The application sends the probe and calls `attachment:seen()` on a verified reply. |
| `requests` | Count requests independently per attachment in fixed windows. Limiting a retry keeps an unresolved receipt recoverable. |
| `checkpoint` | With a projection codec, send a fresh full decision at least every designated number of generations. Without a codec and matching baseline the peer gets a full decision. |

Policy declarations are normalized when the host opens. Unknown fields and invalid bounds fail early. The trusted application can inspect the effective policy and reservations with `host:inspect()`. The status callback receives a detached event with a seat and a status such as `reconnecting`, `reconnected`, `left`, `expired` or `ping`. Application code decides what to publish to other players.

## Replace a broken transport

The following example uses a direct exchange in place of a socket. Keep both the server attachment and the remote controller in trusted application code. Give the screen only `remote.client`.

```lua
local remote
local function notify(change) remote.client:notify(change) end
local exchange, reason, attachment = host:bind(1, notify)
assert(exchange, reason)
remote = Porta.remote(exchange)
local client = remote.client
local page = assert(client:page())

-- On loss, each side retires its own transport.
assert(attachment:disconnect())
assert(remote:disconnect())

-- The application admits the returning participant to the existing seat.
local nextExchange, problem, nextAttachment = attachment:reconnect(notify)
assert(nextExchange, problem)
attachment = nextAttachment
local outcome = assert(remote:recover(nextExchange))
local current = assert(client:page())
```

A server attachment is local to the trusted host. Keep it with the application's existing admission record. Never serialize it, let a peer choose its seat, or treat a wire binding number as proof of identity. After replacement, old socket callbacks cannot disconnect the new attachment. An intentional departure calls `attachment:leave()`, including while the seat is reserved. Release the client with `remote:close()`.

Porta cancels old forecasts and retires the old page even when the game revision stays unchanged. Recovery verifies a newer attachment for the same binding and requires a full projection. The first page read consumes this checkpoint. Existing watchers receive the recovery result as their second argument. A mounted Forma panel keeps its original client and reconciles its own pending input.

| Recovery status | Meaning |
| --- | --- |
| `current` | No submission was outstanding. |
| `accepted` | The exact pending request matches the host's retained accepted input. The result includes the original `receipt`. |
| `unconfirmed` | The host cannot confirm that input. Show the current decision. Porta never automatically resubmits it. |

For scheduled attempts, supply `retry = { grace = 30, interval = 2, attempt = dial }` in the second argument to `Porta.remote`. Call `remote:update(dt)` on the transport owner's loop. The callback returns an already admitted exchange and optional replacement `send` and `close` functions in a table, or `nil, reason, terminal`. A terminal refusal or elapsed deadline closes the client. The server deadline is definitive. Keep blocking network operations off the drawing thread. A failed checkpoint disposes the candidate transport through its close callback. The server must observe that loss on the new attachment. `remote:status()` reports connection state, pending input and remaining retry time.

`attachment:activity()` counts requests, rate limits and committed inputs. Only successful provider submissions increase `commits`. A query, heartbeat or replayed receipt cannot earn another commit. The existing admission service owns any profile-specific allowance.

## Host several games

```lua
local pool = Porta.rooms {
    rooms = { "east", "west" },
    seats = { "north", "south" },
    policy = { reconnect = { grace = 30 } },
    start = function(room, loadouts)
        return Porta.strata(openGame(room, loadouts))
    end,
}
local exchange, why, attachment = pool:match(member, loadout, notify)
assert(exchange, why)
local lobby = pool:membership(member)
if lobby.status == "starting" then
    assert(pool:prepare(lobby.id))
end
```

- Call `pool:catalog()` for detached public presence. A room may be declared by ID or by a record with `id` and `label`. Presence never allocates a seat or opens a game.
- `pool:match` fills a public waiting room before an empty one. `pool:join(id, member, loadout, options)` uses a specific room. Supply a server-assigned `options.seat` for staged seating and `options.notify` for changes. Member IDs are application-assigned public scalar identities.
- Set `options.private = true` only after the application authorizes a private creation or join. Public presence hides occupancy. The first member holds the lobby role. A connected successor keeps that role when the original member returns.
- Publish the `starting` state before calling `pool:prepare(id)`. The factory receives detached loadouts by seat. A failed start leaves the room available for another explicit attempt. No gameplay projection exists before a successful start.
- Call `pool:update()` regularly. Reconnect through the original attachment. A leave or expiry ends the current game, retires the old projection and returns remaining members to the lobby. Room policies use `"release"` for both departures. An empty private lobby loses its reservations. `pool:close()` shuts down all rooms.

## Private projection changes

Inject the same codec as `patch` on the server and client. Its `diff(before, after)` returns detached operations and its `apply(before, operations)` returns a detached decision. Porta keeps one baseline per attachment. A mismatched base or failed application requests one fresh checkpoint. Change notifications still travel separately from request/reply exchanges.

See the [room tests](../tests/features/hosting/rooms.lua) for staged starts and the [projection test](../tests/features/hosting/projections.lua) for recovery after a missed baseline.
