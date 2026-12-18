# Strata examples

[Documentation](../../libs/strata/docs/README.md) / Examples

These optional examples demonstrate how different games use Strata. Each game defines its own commands, events and vocabulary. Files under `tests/features` run as host programs. From the Strata directory, try `ctest --test-dir build -V -R 'features/player/prompts/pending.lua'`. Some examples define a game for a separate host to run.

## Standalone examples

| Try this | What to inspect |
| --- | --- |
| [Play Last Stone, a two-player counting game](stones/play.lua) | [Build a complete game](../../libs/strata/docs/handbook/turn.md) and [test every legal ending](../../libs/strata/tests/features/authoring/analysis/stones.lua). |
| [Restore a pending choice](../../libs/strata/tests/features/authoring/catalog/symbols.lua) | Submit a parcel, reopen the match and verify who can choose the depot. |
| [Drive a player endpoint](../../libs/strata/tests/features/player/decisions/player_decisions.lua) | Bind a view, preview a choice and submit it. |
| [Author a movement ability](rulebook/expansion.lua) | Call only the operations exported by the [game](rulebook/game.lua). |
| [Organize an inventory](inventory.lua) | [Run the example](../../libs/strata/docs/standard.md#try-the-example) to place an item, equip it and schedule its return. |
| [Redirect a hit and echo it](encounter/play.lua) | Compare a fork with live state. Follow the original target, amended target, Damage dealt, HP lost and a reaction. |
| [Reverse a payment](exchange.lua) | [Run the host](../../libs/strata/tests/exchange.lua) to compensate through the same transfer procedure while preserving the first payment. |
| [Transfer a pending effect](../../libs/strata/tests/features/player/prompts/pending.lua) | A different player answers without spending the original cost or drawing a new random number. |
| [Resolve a trigger after its source leaves play](../../libs/strata/tests/features/state/creation/inheritance.lua) | Resolve using historical power after cleanup and save/restore. |
| [Replace the next destination](../../libs/strata/tests/features/intervention/proposals/destination.lua) | A rejected attempt preserves the use. Successful moves accumulate distinct visited positions. |
| [Take back an input](../../libs/strata/tests/features/history/corrections/contract_takeback.lua) | Verify that surviving evidence retains its ordered contents after reconstruction. |
| [Trace an entire play](../../libs/strata/tests/features/history/causes/events.lua) | Sum immediate, nested and deferred losses without including unrelated historical reads. |

## Repeat an action with trusted rules

A new command can repeat the latest completion among procedures with unrelated argument lists. The approved set is explicit. The procedure being repeated needs no history fields or special hooks.

```lua
local D = require("lua.standard.definition")
local H = require("lua.standard.history")

local repeatAction = D.command("RepeatLastAction", "",
    H.repeat_latest({"Award", "Reset"}))
```

In the [test](../../libs/strata/tests/features/history/causes/causes.lua), Award requests 6, a before rule reduces that to 5, and the engine records the effective arguments. Repeating Award proposes 5 and the same rule reduces that to 4. An author can also follow an Earned fact to the original request for 6. The distinction between replaying inputs, repeating an action and compensating a prior change matters in play.
