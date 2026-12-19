# QNTK examples

Start in the [QNTK checkout](../README.md). Chess, Chess2 and Relay use the framework. Each library has its own directory here for demonstrations that use its public API directly.

| Example | What to try | Run from the checkout root |
| --- | --- | --- |
| [Chess](chess/README.md) | Play a turn, preview choices and undo a move | `./bin/qntk examples/chess` |
| [Chess2](chess2/README.md) | Play the Strata rulebook with the Chess screen | `./bin/qntk examples/chess2` |
| [Relay](relay/README.md) | Interrupt a payment and resume a private response | `./bin/qntk examples/relay` |
| [Lantern Court](forma/lantern_court/scene.lua) | Pick a tile, move the courier and switch palettes | `love examples/forma/lantern_court` |
| [Switchboard](forma/switchboard/game.lua) | Turn on all five switches with pointer or keyboard input | `love examples/forma/switchboard` |
| [Last Stone](strata/stones/play.lua) | Follow a scripted match through a rejected move | `luajit examples/strata/stones/play.lua libs/strata/build/libstrata.dylib` |
| [Checkpoint](memoria/checkpoint.lua) | Save a pending Courier choice and reopen it in another process | Follow the [two-run instructions](../libs/memoria/README.md#save-a-strata-session) |

Build the native engine with `./bin/qntk build` before running the Strata and Memoria examples. On Linux use `libstrata.so` in place of `libstrata.dylib`.

The [Strata examples](strata/README.md) also cover [damage and reactions](strata/encounter/game.lua), [movement and permissions](strata/rulebook/game.lua), [parcel delivery](strata/courier/game.lua), [inventory](strata/inventory.lua), [payment reversal](strata/exchange.lua) and [player requests](strata/player.lua).

Run `./tools/check.sh all` for headless verification. The libraries keep their regression tests under `libs/`. Tests that exercise an example load the same source shown here.
