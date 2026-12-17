# Build a game against QNTK

[Intent](../INTENT.md) · [Chess](../examples/chess/README.md) · [Architecture](architecture.md)

Choose the QNTK checkout you want to use. The launcher resolves its libraries and native engine from that checkout. Your game can live anywhere. The development launcher supports macOS and Linux with CMake, a C++17 toolchain, LuaJIT and LÖVE 11.x for graphics.

## Try the included game

From the QNTK root, run these commands separately.

```sh
./bin/qntk build
./bin/qntk test examples/chess
./bin/qntk run examples/chess
```

The first run builds a missing engine. Run `build` again after changing native sources. For a game in another directory, run `/path/to/QNTK/bin/qntk run /path/to/game` or run the same launcher without the directory from the game root. The launcher sets the Lua search path and native library for that process. It starts LÖVE with your game directory or LuaJIT with your game's `tests/run.lua`.

Keep the game in its own repository. Point its launch script or development tooling at one tested SDK checkout. Use a separate native build directory per checkout. A toolkit upgrade should be a deliberate dependency change. See [verification and versioning](development.md#using-a-tested-checkout).

## What belongs in the game

The [chess entry point](../examples/chess/main.lua) is a complete application bootstrap.

```lua
local qntk = require("qntk")

qntk.run {
    game = require("game"),
    screen = require("ui.screen"),
    background = {.066,.14,.145},
}
```

The [game declaration](../examples/chess/game.lua) names the rules, public surface and game policies. The [screen](../examples/chess/ui/screen.lua) describes a Forma layout and how to interpret actions. Keep the application's window settings and save identity in [conf.lua](../examples/chess/conf.lua).

### qntk.match(game, options)

Open a local human match without a window. For a headless chess test with temporary storage, use the following from the game directory through the launcher.

```lua
local qntk = require("qntk")
local match = assert(qntk.match(require("game"), {
    backend = qntk.memoria.memory(),
}))
local row = match.routes[1]
local forecast = assert(match:preview(row))
assert(match:play(row))
assert(match:undo())
match:close()
```

| Game field | Contract |
| --- | --- |
| `rules(initial)` | Build a fresh Strata rulebook. The optional initial value comes from the host. Restart calls the factory with the default position. |
| `surface` | A [Strata player surface](../strata/docs/players.md) or a function of the current session that returns one. A factory binds fresh closures after restore or undo. |
| `players` | Number of local humans. Defaults to one. |
| `seat(session)` | Choose the active participant, including during prompts. Defaults to seat one. |
| `result(view, routes, request, answers)` | Optional adjudication. Return a truthy result to finish play. |
| `save` | Optional table with `name` and `format`. Enables resume and checkpointing on play, undo and restart. Omit for transient play. |
| `undo` | Set to true to retain one previous position in memory. |

Options supply an existing save directory via `location` or a Memoria `backend` when persistence is enabled. The desktop adapter uses the application's LÖVE save directory under `matches/`. An optional `initial` starts a fresh scenario. An optional `library` overrides the native library path for a host.

A missing checkpoint starts a new game. Other load failures return `nil, code`. Invalid configuration or a malformed rulebook raises a Lua error. An accepted move that fails to save restores the previous position and returns `nil, reason`. A conflicting writer requires reopening the match. Undo history expires on restart or close.

### Decisions and controls

Read `view`, `seat`, `routes`, `request`, `answers`, `result` and `canUndo` from the match. Pass an original current route or answer to `:preview(row)` for a projected view or `:play(row)` to act. Use `:undo()` and `:restart()` for explicit replacement. Mutations return true on success or `nil, reason` on refusal. Read the current rows again after a change or rollback.

Use `match:controls()` for a local screen. It exposes those operations and the current public decision. The trusted host retains `match.session`, `match.host` and `match:close()`. Bypassing the match to mutate these handles bypasses its checkpoint and turn policy. Use the standalone APIs for custom lifecycles, network clients, controllers, nested decisions or numeric ranges.

### qntk.run(app) and qntk.screen(layout)

Call `run` once from a LÖVE entry point. It installs load, draw, mouse movement, mouse focus, left-click, Escape and quit callbacks. The optional `background` is a LÖVE color. The screen factory receives scoped controls and returns a layout with `width`, `height`, Forma `body`, optional origin `x` and `y`, and an optional `underlay()` painter.

The layout's optional `input` object can implement `:point(id)`, `:activate(id)` and `:clear()`. IDs come from Forma's action regions. Leaving the window sends a nil point. Escape clears selection. Drawing and hit testing share one scaled coordinate system.

For a custom event loop, use `qntk.screen(layout)` and forward `:draw()`, `:point(x,y)`, `:press(x,y)`, `:leave()` and `:cancel()`. Call `:close()` on the screen and match at shutdown. Requiring QNTK alone installs no callbacks. The lazy fields `qntk.strata`, `qntk.porta`, `qntk.forma` and `qntk.memoria` resolve to the underlying libraries.
