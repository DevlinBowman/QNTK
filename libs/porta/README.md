# Porta

Porta runs a game session and gives each participant a client. A player can inspect their view, explore a decision, preview a choice and submit it. The same client works against a local game, a connected host or a recording.

The game supplies the rules and decides what each participant may see. Porta binds participants to those views, drives controllers and handles delivery. An optional Forma component turns published decisions into controls.

[Start a session](#start-a-session) · [Make a decision](#make-a-decision) · [Follow changes](#follow-changes) · [Use Forma](#use-forma) · [Manage participants](#manage-participants) · [Host and recover](docs/hosting.md) · [LAN hosting and discovery](docs/network.md) · [Record or connect](#record-or-connect) · [Other games](#other-games) · [Run the checks](#run-the-checks) · [Source guide](porta/README.md) · [Design principles](engineering/goal/README.md)

## Start a session

Put [porta.lua](porta.lua) and the [porta directory](porta/) together on the Lua module path. The core runs on LuaJIT and Lua 5.5. Strata games need the Strata Lua modules and native library. Forma controls need Forma and its drawing environment.

If your game has already opened a Strata session and declared its [player surface](../strata/docs/players.md), use both directly.

```lua
local Porta = require("porta")

local host = Porta.create {
    game = { session = game, surface = surface },
    players = { Porta.human(), Porta.bot(choose) },
}
local client = host:client(1)
```

The trusted application keeps `host`. Give the screen only `client`. The two array positions in this example are the game's actor identities. A game that already supplies `player(seat)` can pass that game directly and use named seats. Porta maintains one endpoint per participant. It never needs a second list of legal actions.

See the [Strata integration test](tests/integration/strata.lua) for a complete session with protected attempts, alternative prices and a pending prompt.

## Make a decision

```lua
local decision = assert(client:decision())
local view = decision.state.view
local commands = decision.state.routes
local prompt = decision.state.request
local answers = decision.answers
```

This gives you detached plain data from one revision. A prompt and ordinary commands can coexist. Keep the returned rows for input. Display names, positions in a list and preview identities cannot identify a live submission.

| Operation | Result |
| --- | --- |
| `client:view()` | The player's current projection |
| `client:actions()` | Published command rows |
| `client:choices(row)` | A branch with its own `routes` and any public feedback |
| `client:preview(row)` | An authorized forecast, separate from the accepted view |
| `client:submit(row)` | A receipt, or `nil, reason` |
| `client:page()` | A client-side convenience object for grouping and scoped input |

A row with `more` supports expansion. If it also has `direct`, the user may submit it immediately. Respect `preview = false` on commands and prompts. Pass the advertised decline row to submit an optional refusal. Zero is a valid numeric answer.

For alternative prices, iterate `for first, methods in page:actions() do`. Each group comes from Strata. When a prompt is open this iterator covers its answers and `page.state.routes` still contains commands. Large numeric prompts expose `page.range.min` and `page.range.max`. Use `page:previewAnswer(value)` to forecast the result and `page:answer(value)` to submit it.

`page:accepts(row)` checks that the page is current and issued that exact, unchanged row. This includes answers and expanded children. Copied or edited rows fail the check. Use it when a screen may only act on displayed choices. The opaque `page.decision` identifies one publication, even if another page has the same revision. Direct page operations also support explicit provider input, which still requires provider authorization.

After a successful submission or a stale view, read again. When delivery is uncertain, `client:pending()` is true. Use `client:retry()` on the same binding to retrieve the original receipt. Porta prevents a second submission while the first is unresolved.

## Bind a restricted participant

`Porta.controls(read, commit)` supplies the [screen contract](porta/client/decisions/controls.lua) for a provider. The host retains the page. Its `read()` callback returns the **same current page** until replacement, a page and a reason to suspend input, or nil and a reason to retire it. Retained controls resolve the current publication on each call.

Use `controls:actions()`, `:accepts(row)`, `:canPreview(row)`, `:choices(row)`, `:preview(row)`, `:previewAnswer(value, decision)`, `:play(row)` and `:answer(value, decision)`. The preview returns the projected view, nil and the complete response. Pass the displayed `controls.decision` for delayed numeric responses. The optional trusted `commit(send)` runs the submission once and may coordinate persistence before returning. By default a successful submission returns true, nil and the receipt. See the [provider-only tests](tests/features/client/controls.lua).

## Follow changes

Read once to establish the binding. A custom screen can then subscribe to changes instead of polling in its drawing loop.

```lua
local page = assert(client:page())
local stop = client:watch(function(reason)
    if reason == "closed" then
        page = nil
        return
    end
    page = assert(client:page())
end)
-- Call stop() when the screen leaves.
```

A successful submission, a stale decision or an incoming change retires the current page and cancels its preview. The callback runs synchronously and can read a fresh page. Schedule the next input after the callback returns. If a receipt is pending, Porta coalesces changes until retry resolves the attempt. Closing the client delivers `"closed"` once and releases listeners.

Local clients receive host changes automatically. A host can supply `diagnostic(kind, problem)` in `Porta.create` to report failed listeners or delivery callbacks without interrupting other participants.

## Use Forma

```lua
local F = require("forma")
local decisions = require("porta.forma") {
    client = client,
    font = love.graphics.getFont(),
}
local ui = F.new()
decisions:bind(ui:mount(decisions.body))
local input = decisions:input(ui)
```

Pass input events to the [Forma control router](../forma/forma/standard/controls/router.lua), and call `ui:draw()` in the draw callback. The component follows local input and opponent changes automatically. Drawing never asks the game for a new decision. Use `decisions:refresh()` to resynchronize a transport that missed a change.

Calling `decisions:input(ui)` ties the subscription to the mounted visit. If the screen already routes input through a shared kit, pass `ui = ui` to the component for the same unmount cleanup. Without either hook, call `decisions:disconnect()` when removing the component. The application keeps ownership of the client.

Supply an existing `kit` to reuse the application's styling. Optional `label(row)`, `preview(result, reason)`, `accepted(receipt)` and `waiting` customize feedback. A `control(kind, row, invoke, id)` function can return a replacement Forma widget for an individual interaction. Returning nil keeps the default. The [headless example](tests/integration/forma/controls.lua) replaces a single target control.

## Manage participants

Call `host:advance()` from the application update loop when ready for one bot input. It returns a receipt, false when idle, or `nil, reason` on failure. A bot receives its own decision with `rows`, `state`, `seat`, grouping, choices and previews. It returns the selected row. Porta submits it. A game may provide `nextSeat()` to designate the current controller. Otherwise Porta visits bots in stable round-robin order.

- `host:pause()` stops submissions and controller advancement. `host:resume()` continues the same session.
- `host:replace(seat, Porta.bot(choose))` revokes the previous connection. Use `Porta.human()` to hand control back.
- `Porta.spectator()` requires an explicit `game.observe(seat)` returning a public record with `version`, `revision` and `view`. The game owns that disclosure. Spectators cannot submit, expand or preview.
- `host:invalidate()` discards current pages after an external authoritative change such as a timer. Porta handles changes from its own submissions automatically.
- `client:close()` releases that local connection. `host:close()` retires all bindings and calls the provider's optional close function once.

For trusted diagnostics, `host:inspect()` returns a detached record with `generation`, `paused`, `closed` and `participants[seat]`. Each participant reports its declared `kind`. An active `connection` reports its binding, the cached page revision if present and the last accepted submission's request ID, generation and input revision. Inspection never reads the provider or returns player views. Replacement clears the connection while previously returned records stay unchanged.

See [Hosting and recovery](docs/hosting.md) for declarative policies, multi-room admission, heartbeat scheduling, projection changes and reconnecting the same client.

## Record or connect

```lua
local player, events = host:record(seat)
-- Drive the player and advance opponents, then replay offline.
local playback = Porta.replay(events)
```

`host:record(seat)` creates a fresh local binding, revoking its local predecessor. A reserved seat must be recovered or explicitly reassigned. It records both exchanges and incoming changes. During playback, call `playback:advance()` at the point where another participant acted. It delivers one recorded change and returns false when the next step needs client input or the recording is exhausted.

See the [playback test](tests/integration/forma/synchronization.lua) for a screen driven by recorded decisions.

For a remote binding, use `host:bind(seat, sendChange)` as the exchange. Forward each notice to the corresponding `client:notify(change)` on the client update loop. A notice carries version, kind, binding, generation and the attachment epoch after reconnection. Old and duplicate generations return false. A wrong binding returns `nil, "wrong binding"`. The request/reply stream below needs a separate delivery path for notices. A transport without one can still refresh explicitly.

`local exchange, events, captureChange = Porta.record(boundExchange)` captures a custom exchange. Call `captureChange(change)` before forwarding an incoming notice to the client. Recording is opt-in and grows with the exchanges you capture. Treat the data as visible only to that participant. Playback checks the request sequence and rejects branches that were never recorded. Strata's authoritative replay remains separate.

`Porta.connect(exchange, options)` expects a function that returns the response to one request or `nil, reason`. For delayed forecasts, supply `options.send(message, finish)` returning an optional cancellation function. Call `client:request_preview(row, receive)`. Newer requests, page reads, cancellation and closing discard superseded callbacks. Supply `options.close` for transport cleanup and `options.diagnostic(kind, error)` for local transport exceptions.

For a lobby and live notices on one connection, use [Porta Network](docs/network.md). Both peers need the Porta protocol and an application admission layer.

The optional [stream adapter](porta/transport/stream.lua) frames messages on an established byte stream. Use `Stream.client(socket, codec)` as the exchange and feed incoming chunks to `Stream.server(boundExchange, codec, write)` on the host. The socket must support complete writes and exact reads. Run blocking exchanges outside the drawing loop. Applications own peer authorization, protected transport, connection deadlines and reconnect policy. The adapter supplies no public listener or account service.

## Other games

Use `Porta.create { provider = provider, players = players }` for a non-Strata game. [A small independent provider](tests/support/provider.lua) demonstrates the contract. Its `read(seat)` returns a page with public `state` and authoritative `choices`, `preview` and `submit` methods. The provider must validate inputs and publish only authorized fields. The host keeps the live page private.

For an existing local UI with named operations, `Porta.scope(session, names)` exposes only the listed functions that exist and revokes access on close. That adapter expects the session to already return detached records.

## Run the checks

Run these from this directory. All checks are headless.

| Command | Coverage |
| --- | --- |
| `luajit tests/run.lua` or `lua tests/run.lua` | All standalone checks, including authority, client delivery, hosting, discovery and recording |
| `luajit tests/features/authority/participants.lua` or `lua tests/features/authority/participants.lua` | Controller identity, inspection and binding revocation |
| `luajit tests/features/client/synchronization.lua` or `lua tests/features/client/synchronization.lua` | Seat isolation, spectator updates, delayed delivery, dropped receipts and playback |
| `luajit tests/integration/forma/synchronization.lua` | The same Forma screen with local, delayed and recorded decisions, including unmount |
| `luajit tests/integration/strata.lua ../strata ../strata/build/libstrata.dylib` | Real player endpoints, alternative prices, protected attempts, prompts, ranges and replay |
| `luajit tests/integration/forma/controls.lua` | Custom controls, expansion, idle rendering and disposal |
| `luajit tests/features/hosting/policies.lua` and `luajit tests/features/hosting/recovery.lua` | Host policies, interrupted submissions, retry scheduling and seat recovery |
| `luajit tests/features/hosting/rooms.lua` and `luajit tests/features/hosting/projections.lua` | Isolated rooms, projection repair and rejoin |
| `luajit tests/integration/forma/recovery.lua` | Recovery without replacing a mounted panel |
| `luajit tests/features/network/discovery.lua` | Discovery, expiry and intake limits with simulated datagrams |
