# Chess2

Play with `./bin/qntk examples/chess2` from the QNTK root. Select a piece and its destination, or drag it there. The desktop game has its own local save and uses the same Strata rules as the headless example. Resignation and draw claims are available through the Lua API.

Run `./bin/qntk test examples/chess2` to check the rules, screen and save recovery without opening a window.

```lua
local C = require("chess")
local game = require("game")(library)  -- path to the native Strata library
assert(game:Move("e2","e4"))
assert(game:Move("d7","d5"))
assert(game:Move("e4","d5"))
local session = game:inspect()
local capture = session:events(C.Capture)[1]
local departure = session:outcomes(capture, C.Board.departed)[1]
assert(session:ancestry(departure).calls[2].program == C.Capture)
```

## Inspect a capture

Run `./bin/qntk dev examples/chess2` on macOS. In **Strata → Definitions**, follow **Move → ApplyMove → Attack → Capture → Board.departed**. These links come from compiled instructions and are available before the first move. A [relocation](rules/actions.lua) also publishes a departure, so a departure by itself cannot establish a capture.

Play e2–e4, d7–d5, e4–d5. Open **Capture → History** and select the completion. The trace links to the departure and back to **Definition**. Select **declaration** to see the authored Action. From there, **Definition → Board.departed → History** shows four departures across those three moves. Three are relocations and one is the captured pawn. [The headless Inspector check](../../inspector/tests/chess2.lua) drives the same navigation.

For code, `session:consequences(C.Move)` gives the possible call sites across actions. `session:produces(C.Move)` lists the public facts owned by Move itself. [The evidence tests](tests/consequences.lua) compare those two answers to the actual capture and its ancestry after restore and replay.

## Where the concepts live

| Concepts | Definition |
| --- | --- |
| Board, Square, Player, Piece, Pawn, Knight, Bishop, Rook, Queen, King | [chess.lua](chess.lua) declares a grid, participants and six Things with independent movement and attack patterns. |
| Position | [chess.lua](chess.lua) binds the fields and board. [position.lua](position.lua) projects them for the player. |
| Setup | [setup.lua](setup.lua) creates the armies. A puzzle may instead provide two tables of pieces keyed by square. |
| Occupancy, Obstruction | [chess.lua](chess.lua) uses the grid's occupants and blockers directly. |
| Threat, Check | [reach.lua](rules/reach.lua) tests attack patterns even for pinned pieces. |
| Attack, Capture, Double Advance, En Passant, Promotion, Castle | [actions.lua](rules/actions.lua) composes named operations with grid movement and removal. [Castling](rules/castle.lua) moves the partner using the same Relocate action. |
| Move, Turn, Legality | [move.lua](rules/move.lua) checks entry and final king safety in one transaction. |
| Checkmate, Stalemate, Dead Position, Resign | [endings.lua](rules/endings.lua) defines predicates and the resignation command. |
| Repetition, Move Limit, Claim Draw | [repetition.lua](rules/repetition.lua) compares recorded positions and [endings.lua](rules/endings.lua) applies the thresholds. |

## Following a decision

[Game setup](rules/game.lua) derives candidate queries from Reach and AttackRange. [Move](rules/move.lua) declares the source pool, destination condition and promotion options. [The route](route.lua) only selects the public names. The player and rulebook use the same input definitions. To decide mate or stalemate, the rulebook looks for a reply through the same board changes and king safety check as Move. [Result](rules/endings.lua) supplies the reason and optional winner query to both interfaces.

Each move records the position it left in Played. Position equality includes the player, placement by side and kind, castling rights and legal en passant. [The authority tests](tests/authority.lua) exercise direct submissions, replay and restore.

Use `game:ClaimDraw()` for the current position or `game:ClaimDraw("a1","a2")` for a proposed move. The latter tests Move and rolls it back. Only a successful claim enters history. A raw ClaimDraw takes Move's arguments, using `C.ClaimDraw.current` for the current position.

The desktop uses a fresh `chess2-v4` save slot. Earlier saves remain separate. History retains the game's named queries and board transitions. Temporary helper queries may be omitted.

## Limits

Dead Position recognizes bare kings, one knight alone against a king, and bishops all on the same square color. Other positions in which mate is impossible can go undetected.
