# QNTK framework

[Start a game](../docs/quickstart.md) · [Architecture](../docs/architecture.md) · [Framework intent](../INTENT.md)

Start at [qntk.lua](qntk.lua) for the public API. QNTK connects the libraries for one local match. The game supplies its rules, disclosure policy and screen. A headless host can open a match without starting LÖVE.

## Follow a match

| When working on | Follow the code into |
| --- | --- |
| Opening, replacing or recovering a match | [session/match.lua](qntk/session/match.lua) coordinates the [Strata](../libs/strata/README.md) session and rolls back failed saves. |
| Who can act and which choices are current | [session/binding.lua](qntk/session/binding.lua) binds [Porta](../libs/porta/README.md) participants and publishes the active decision. |
| Resuming a save or writing a checkpoint | [session/storage.lua](qntk/session/storage.lua) interprets the game's save declaration and calls [Memoria](../libs/memoria/README.md). |
| Connecting a choice to a screen | [interaction/route.lua](qntk/interaction/route.lua) binds a declared route. [selection.lua](qntk/interaction/selection.lua) maps displayed choices back to issued rows. [input.lua](qntk/interaction/input.lua) connects local commands to [Forma](../libs/forma/README.md). |
| Installing desktop callbacks | [application/love.lua](qntk/application/love.lua) connects the match and screen when the application calls `Q.run`. |

Keep each library's own behavior in its package under [libs/](../libs/). For example, `Q.Action` exposes Strata's declaration directly. `Q.Route` also binds that declaration to the screen, so the binding belongs here.

## Inspect a running game

[QNTK Inspector](../inspector/README.md) connects to the match and screen through its [launch entry point](../inspector/launch/qntk.lua). Use `qntk dev .` on macOS to open it alongside a game. Ordinary game startup leaves the inspector unloaded.

## Load and check the package

The [launcher](../bin/qntk) puts this directory on Lua's search path. A host can also add `<checkout>/qntk/?.lua` and call `require("qntk")`. The package locates the four libraries relative to itself. The [checkout entry point](../qntk.lua) keeps existing root-based imports working.

Run `./tools/check.sh qntk` from the checkout root for [package discovery](tests/package.lua), [match recovery](tests/matches.lua), [decision controls](tests/decisions.lua) and [save migration](tests/migrations.lua). See [development](../docs/development.md) for native build options and integration checks.
