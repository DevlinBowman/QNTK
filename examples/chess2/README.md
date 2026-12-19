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
| Position | [chess.lua](chess.lua) binds the fields and board. [position.lua](position.lua) projects them for the player. |
| Setup | [setup.lua](setup.lua) creates the armies. A puzzle may instead provide two tables of pieces keyed by square. |
| Occupancy, Obstruction | [chess.lua](chess.lua) uses the grid's occupants and blockers directly. |
| Threat, Check | [reach.lua](rules/reach.lua) tests attack patterns even for pinned pieces. |
| Attack, Capture, Double Advance, En Passant, Promotion, Castle | [actions.lua](rules/actions.lua) composes named operations with grid movement and removal. |
| Move, Turn, Legality | [move.lua](rules/move.lua) checks entry and final king safety in one transaction. |
| Checkmate, Stalemate, Dead Position, Resign | [endings.lua](rules/endings.lua) defines predicates and the resignation command. |
| Repetition, Move Limit, Claim Draw | [repetition.lua](rules/repetition.lua) compares recorded positions and [endings.lua](rules/endings.lua) applies the thresholds. |

## Following a decision

[Game setup](rules/game.lua) derives candidate queries from Reach and AttackRange. [Move](rules/move.lua) declares the source pool, destination condition and promotion options. [The route](route.lua) only selects the public names. The player and rulebook use the same input definitions. To decide mate or stalemate, the rulebook looks for a reply through the same board changes and king safety check as Move. [Result](rules/endings.lua) supplies the reason and optional winner query to both interfaces.

Each move records the position it left in Played. Position equality includes the player, placement by side and kind, castling rights and legal en passant. [The authority tests](tests/authority.lua) exercise direct submissions, replay and restore.

Use `game:ClaimDraw()` for the current position or `game:ClaimDraw("a1","a2")` for a proposed move. The latter tests Move and rolls it back. Only a successful claim enters history. A raw ClaimDraw takes Move's arguments, using `{C.Position.state,C.Position.state,0}` for the current position.

The desktop uses a fresh `chess2-v3` save slot. Earlier saves remain separate. History retains the game's named queries and board transitions. Temporary helper queries may be omitted.

## Limits

Dead Position recognizes bare kings, one knight alone against a king, and bishops all on the same square color. Other positions in which mate is impossible can go undetected.
