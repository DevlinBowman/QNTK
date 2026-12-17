# Chess as a usability benchmark

[First application](quickstart.md) · [Chess walkthrough](../examples/chess/README.md)

The baseline is the playable example with turn indicators, mobility, attack inspection, previews, autosave and undo, before the framework migration. The comparison counts the application Lua files, including comments and blank lines. It excludes the shell launcher, SDK, tests and prose. Keep an eye on what the developer needs to understand as well as how much code they maintain.

| Game responsibility | Before | First framework pass |
| --- | ---: | ---: |
| Entry point, path setup and match coordination | 112 | 18 |
| Screen and viewport | 55 | 25 |
| Rules and results | 258 | 258 |
| Public surface | 87 | 87 |
| Remaining interface and window configuration | 507 | 507 |
| **Total** | **1,019** | **895** |

The author now supplies [one entry point](../examples/chess/main.lua) and [one game declaration](../examples/chess/game.lua). QNTK handles library discovery, native selection, active player binding, row lifetime, checkpoints, failed writes, undo, restart, window callbacks, viewport scaling and unmounting. The old local path bootstrap and match coordinator were removed.

The first pass removed 124 lines from chess. The SDK grew shared code and tests to support the same lifecycle across games. Chess still owns what a square means, what each player may see, which moves to propose, how play ends and what the board looks like. Future changes should examine repeated authoring work such as mapping published choices to targets. Preserve multiple promotion choices and their distinct previews.

## Reproduce the measurement

```sh
python3 -B tools/chess_benchmark.py --test
```

The [benchmark](../tools/chess_benchmark.py) prints current counts and copies only the example's Lua files into a temporary directory outside the checkout. It runs the selected SDK launcher against that game. Omit `--test` to count only. The automated checks use a headless graphics fixture.

Require the same legal move counts, special moves, inspection, turn display, promotion, replay, save conflict recovery, resume and input behavior. [A second rulebook](../tests/integration/framework.lua) checks pending choices, isolated matches, empty or incompatible saves and stale input independently of chess.

## Authoring pass

The [pawn](../examples/chess/pieces/standard.lua) now supplies the movement uses and promotion choices. The [route](../examples/chess/rules/route.lua) supplies the public mapping to the surface, history and selection. The panel and initial focus use only issued options. Run `luajit tools/audits/pawn.lua variant` to change the pawn in isolation and verify those paths. The [developer guide](authoring.md) explains how to define a tool.

The [courier test](../tests/integration/authoring.lua) exercises dependent choices through the scoped match, including recovery and expiry. Chess still needs fully probed moves. Counting an expandable branch as a legal reply can change a checkmate result.

The [ownership check](../examples/chess/tests/ownership.lua) follows an individual unit through movement, promotion, castling, undo and reopening. For a pawn, the Moved fact also identifies the exact PawnStep occurrence. The [surface](../examples/chess/surface.lua) follows that reference to the authored application site. [Identity checks](../examples/chess/tests/identity.lua) verify that selecting e2–e4 returns one move at `movement.2` in `receipt.evidence.moves`. Moving a knight returns a move without a pawn site. Each [receipt](quickstart.md#inspecting-accepted-results) uses the submitting player's published history.
