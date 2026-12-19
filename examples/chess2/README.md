# Chess2

Play with `./bin/qntk examples/chess2` from the QNTK root. Select a piece and its destination, or drag it there. The desktop game has its own local save and uses the same Strata rules as the headless example. Resignation and draw claims are available through the Lua API.

Run `./bin/qntk test examples/chess2` to check the rules, screen and save recovery without opening a window.

```lua
local game = require("game")(library)  -- path to the native Strata library
assert(game:Move("e2","e4"))
assert(game:Move("d7","d5"))
assert(game:Move("e4","d5"))
assert(#game:inspect():events("Capture") == 1)
```

## Where the 32 concepts live

| Concepts | Definition |
| --- | --- |
| Board, Square, Player, Piece, Pawn, Knight, Bishop, Rook, Queen, King | [chess.lua](chess.lua) declares a grid, participants and six Things with independent movement and attack patterns. |
| Position | [position.lua](position.lua) reads members, side to move, castling rights and any legal en passant reply. |
| Setup | [setup.lua](setup.lua) creates the armies. A puzzle may instead provide two tables of pieces keyed by square. |
| Occupancy, Obstruction | [chess.lua](chess.lua) uses the grid's occupants and blockers directly. |
| Threat, Check | [reach.lua](rules/reach.lua) tests attack patterns even for pinned pieces. |
| Attack, Capture, Double Advance, En Passant, Promotion, Castle | [actions.lua](rules/actions.lua) composes named operations with grid movement and removal. |
| Move, Turn, Legality | [move.lua](rules/move.lua) checks entry and final king safety in one transaction. |
| Checkmate, Stalemate, Dead Position, Resign | [endings.lua](rules/endings.lua) defines predicates and the resignation command. |
| Repetition, Move Limit, Claim Draw | [adjudicate.lua](adjudicate.lua) applies the declared thresholds to committed or proposed positions. |

## Where the declarations run out

- **Move generation.** [Game setup](rules/game.lua) asks the grid to derive searches from Move and AttackRange. Double advance and castling enter through [Reach](rules/reach.lua). [Candidates](candidates.lua) binds the current piece kind and direction, then checks Reach before [position.lua](position.lua) expands promotion options. Strata tests the complete commands through `viability`. Lua supplies the resulting count to mate and stalemate.
- **Consequences.** [move.lua](rules/move.lua) orders special actions, resets the clock and expires en passant. A grid relocation alone cannot say which effects belong to that move.
- **History.** Lua computes position equality and counts visits. `game:ClaimDraw()` tests the current position. `game:ClaimDraw("a1","a2")` tests a proposed move on a fork. Desktop resume rebuilds visit counts from retained moves. Native replay preserves moves and resignation. Accepted draw claims and final adjudication remain in Lua.
- **Dead positions.** The query recognizes bare kings, one knight alone against a king, and bishops all on the same square color. Other positions in which mate is impossible can go undetected.
