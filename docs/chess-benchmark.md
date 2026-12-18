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

The first pass removed 124 lines from chess. The SDK grew shared code and tests to support the same lifecycle across games. Chess still owns what a square means, what each player may see, which moves to propose, how play ends and what the board looks like.

## Input and identity pass

The application now uses [one selection model](../forma/forma/standard/input/selection/model.lua) for mouse, keyboard, gamepad and touch. It keeps the rules for board keys, initial focus and the promotion overlay. The new input conveniences add game code compared with the first pass. The benchmark also checks whether the different physical paths produce identical saved state, whether an old row can be replayed after undo and whether held gestures survive cancellation. Run the counter below for current totals.

## Promotion as a composition test

The [pawn authoring audit](pawn-audit.md) traces a declaration across all four libraries. It tests what happens when an author removes one promotion, follows a generated choice or adds a final guard.

A player takes a pawn from a7 to a8. The destination alone leaves four legal moves. The same `accept` intent can choose a square, choose a promotion or confirm a new game. The active Forma target and the current decision give that intent its meaning.

The [device test](../examples/chess/tests/devices.lua) selects the squares by pointer and chooses each promotion by gamepad in a fresh match. Queen and rook both give check. Bishop and knight both avoid check. Neither the destination nor the check indicator identifies the choice. Verify the exact preview row, the pawn and its chosen promotion in move history, and the same history after reopening the save. The old permission must expire.

## Authoring pass

The [pawn](../examples/chess/pieces/standard.lua) now supplies the movement uses and promotion choices. The [route](../examples/chess/rules/route.lua) supplies the public mapping to the surface, history and selection. The panel and initial focus use only issued options. Run `luajit tools/audits/pawn.lua variant` to change the pawn in isolation and verify those paths. The [developer guide](authoring.md) explains how to define a tool.

The [courier test](../tests/integration/authoring.lua) exercises dependent choices through the scoped match, including recovery and expiry. Chess still needs fully probed moves. Counting an expandable branch as a legal reply can change a checkmate result.

The [ownership check](../examples/chess/tests/ownership.lua) follows an individual unit through movement, promotion, castling, undo and reopening. For a pawn, the Moved fact also identifies the exact PawnStep occurrence. The [surface](../examples/chess/surface.lua) follows that reference to the authored application site. [Identity checks](../examples/chess/tests/identity.lua) verify that selecting e2–e4 returns one move at `movement.2` in `receipt.evidence.moves`. Moving a knight returns a move without a pawn site. Each [receipt](quickstart.md#inspecting-accepted-results) uses the submitting player's published history.

## Shared machinery pass

With the same pickup, animation and pixel snapping controls on both sides, the application went from 1,386 to 1,173 Lua lines. This comparison isolates the extraction from the earlier framework migration.

| Chess responsibility | Before | After |
| --- | ---: | ---: |
| Vocabulary and piece catalog | 112 | 95 |
| Attack geometry and offset compilation | 112 | 25 |
| Promotion choices and admission | 51 | 30 |
| Public view, candidates and history | 86 | 56 |
| Input binding | 87 | 29 |
| **Affected files** | **448** | **235** |

The [warehouse test](../tests/integration/transfer.lua) uses the same API with a rectangular grid, named tools, sparse delivery rates and scoped references. One reachable bay fails a guard after a tentative write. That bay must stay out of the offered routes. The test also checks preview, undo, expired input and restored history. Chess owns the meanings of the axes, blockers, attack rules, promotion eligibility, end conditions and presentation.

## Reproduce the measurement

```sh
python3 -B tools/chess_benchmark.py --test
```

The [benchmark](../tools/chess_benchmark.py) prints current counts and copies the example's Lua files and assets into a temporary directory outside the checkout. It runs the selected SDK launcher against that game. Omit `--test` to count only. The automated checks use a headless graphics fixture.

Require the same legal move counts, special moves, inspection, turn display, promotion, replay, save conflict recovery, resume and input behavior. [A second rulebook](../tests/integration/framework.lua) checks pending choices, isolated matches, empty or incompatible saves and stale input independently of chess.
