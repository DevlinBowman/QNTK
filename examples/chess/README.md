# Chess with QNTK

Two people share one board. From the QNTK root on macOS or Linux, run the example with LÖVE 11.x and LuaJIT. The launcher builds Strata if needed using CMake and a C++17 compiler.

```sh
./examples/chess/run.sh
```

Click **e2** and then **e4**. Black can reply with **e7** and **e5**. Select the knight on **g1** to see its legal destinations. Click again or press Escape to cancel a selection. When a pawn reaches the far rank, choose Q, R, B or N in the side panel.

Close the window and launch again. The last completed move, turn and history return. **Undo** takes back the most recent move made since launch. **New game** asks for a second click before replacing the one local save in LÖVE’s `qntk-chess/matches` directory.

## Try the same move four ways

From the opening position White starts navigation on **e2**. Black starts on **e7**.

- **Mouse** — click e2 then e4, or hold and drag the pawn. It swings from the point you grabbed and keeps animating even when board animations are paused. Release over a legal square to move. On a miss, the piece falls straight down until its feet touch the next horizontal grid line, even over an empty square. It squashes and stretches with its feet planted, flips once and lands upright on its starting square.
- **Keyboard** — press Enter, Up twice, then Enter. Alternatively hold Space, move up twice and release.
- **Controller** — press A, move up twice with the D-pad or stick, then press A. Alternatively hold X, move up twice and release X.
- **Touch** — tap the source and target or drag a piece onto a destination.

The gold outline tracks keyboard and controller focus. Escape, B or right click cancels. Promotion restricts focus to the four choices. The [device tests](tests/devices.lua) compare the serialized position reached by each path. [Input profiles](../../docs/input.md) map physical controls to intents.

## Add a piece

Load [the Scout variant](pieces/scout.lua) before loading `game`. The [roster](pieces/roster.lua) registers the declaration, stable board code, FEN letter and material policy together. The ordinary catalog supplies movement, inspection and rendering. Artwork is a separate choice. Scout reuses the knight sheet.

Registration leaves the starting position and promotion choices alone. For example, use `7k/8/8/8/3S4/8/8/7K w - - 0 1` to place a white Scout on d4. This example counts it as sufficient mating material. Give a variant its own save format as in the [screen test](tests/scout_screen.lua).

## Artwork

Board and piece art by [GCHOC / bz.gamedev](https://bzgamedev.itch.io), released under [CC0](assets/ReadMe.txt). [The board](ui/board.lua) uses bordered variant 1. Set `variant` to `3` for the black frame. The [six piece sheets](assets/Chess%20Pieces/) each contain four 16×16 poses across, with White above Black. [The renderer](ui/pieces.lua) uses the same sheets for pieces and move silhouettes. The board and held piece use separate Forma clocks with a 250 ms pose interval.

[Public Pixel](assets/fonts/PublicPixel.otf) v1.24 by [GGBotNet](https://ggbot.net) is the typeface for the board and controls. Its [CC0 license](assets/fonts/License.txt) is included with the font.

[Forma’s pixel grid](../../libs/forma/docs/pixel-arena.md) centers the sprites at whole physical scales. The board fills the same 64 controls at every window size. [Text](ui/text.lua) uses Forma’s typography projector to rasterize Public Pixel at the current display scale and snap each line to the physical grid.

## Read the board

The turn banner changes color with the player. It shows the active side even while you inspect an opposing piece. The count below it includes each legal promotion choice.

- A **mint outline** follows the silhouette of each piece the active player can legally move. Blocked pieces and the waiting side keep their usual edges.
- An attacked piece turns **coral for White** or **deep red for Black**. It keeps its mint outline if it can move. Hover over it to outline its attackers and see their squares. The count covers both sides. A pinned piece can still attack a square under chess rules, so the danger color alone does not guarantee a legal capture.
- Select a piece to see its **silhouette** on every legal destination. A small silhouette in the corner keeps a capture target visible.
- The sidebar switches control movement outlines, danger colors and **Animations**. Pause or resume the current pose without changing the selection, turn or saved position.

Select **Pixel grid** to cycle held pieces through **Native**, **Fine** and **Screen**. At the default 4× sprite scale, movement and rotation resolve in blocks of 4, 2 or 1 display pixels respectively. Native is the initial setting. All three keep the original colors, a one-artwork-pixel outline, and full pointer precision for drops. The [pickup attachment](ui/pickup.lua) uses [Forma prefabs](../../libs/forma/docs/prefabs.md). Tune lift, swing, bob, fall timing and landing in the [motion profile](ui/motion/profile.lua). In `fall = motion.fall { duration=.24, speed=2, ease=motion.ease.quadIn }`, change `speed` to 3 for an 80 ms descent or 1 for 240 ms. Set `ease=motion.ease.linear` for constant speed. The separate `impact` recipe controls compression and recovery. The [return path](ui/motion/rebound.lua) uses the captured square and sprite footprint independently of the pointer's drop target.

Try **e2–e4**, then **d7–d5**. Both pawns are attacked. Select the pawn on **e4** and hover over **d5**. The preview shows the black queen on **d8** attacking the pawn after the capture. Press Escape to cancel, or click **d5** to play it. Hover over a promotion choice to preview that specific piece.

[Forma selection](../../libs/forma/forma/standard/input/selection/model.lua) indexes legal routes once per decision. [The guide](ui/guide.lua) combines those choices with attacks. [The surface](surface.lua) uses Strata’s existing `Attacks` and `InCheck` queries for the current position and Porta's move previews. Hovering runs the move on a temporary branch. Only submitting the move writes a Memoria checkpoint.

## Define a piece

Start with [all six piece declarations](pieces/standard.lua). [Chess](chess.lua) defines their vocabulary with [QNTK authoring tools](../../docs/authoring.md). The pieces supply the attack patterns and sprite sheets. The pawn also supplies the two advances, captures and promotion options.

Read each offset as `{dx, dy}` in files and ranks. The knight and king use board offsets. The pawn sets `relative = true`, so Black rotates the same offsets by half a turn. The two capture offsets drive attacks, ordinary captures and en passant. Sliding pieces use lines because blockers affect how far they can travel.

Run `luajit tools/audits/pawn.lua variant` from the QNTK root after building Strata. This changes the pawn in memory for one test process. It removes the double step and offers knight before rook as the only promotions. It checks acceptance, focus, preview and resumed history without touching a player's save.

The [second mover test](../../tests/integration/movers.lua) gives a rook two ways to reach d4 from d2. Only one grants an en passant reply. See [how to declare overlapping moves](../../docs/authoring.md#two-ways-to-reach-one-square). This variant runs headlessly in its own process with an in-memory save.

The king declares Travel and Castle separately. A second movement may reach the same square without moving a rook. If two automatic alternatives match, inspect the reported sites and narrow their conditions or explicitly offer the player a choice. The [castling regression](../../tests/integration/castling.lua) exercises both cases.

## Follow a rule through the game

Start at [Move](rules/play.lua) to see what happens in order. The [rulebook](rules/game.lua) assembles the programs. To change one part, follow its definition.

| Decision | Where it lives |
| --- | --- |
| Which squares are attacked, including by pinned pieces? | [Geometry](rules/geometry.lua) uses the piece patterns. Castling, check and the player view use its queries. |
| Which destinations can a piece try? | [Movement](rules/movement.lua) shares Reachable between validation and destination filtering. Move checks king safety after the transfer. |
| Which occupant moves or leaves? | [Transfer](rules/transfer.lua) preserves the unit and vacates squares. [Capture](rules/capture.lua) observes the occupant before the writes. |
| What travels with a special move? | [Castling](rules/castling.lua) defines each lane and its companion transfer. [En passant](rules/pawn.lua) specifies the consumed grant separately from the victim. |
| What can the player choose? | [Choices](rules/choice.lua) supplies the command inputs and Moved payload. [Promotion](rules/promotion.lua) owns the available replacements, their validation and the kind change. |
| What breaks a run of quiet moves? | [The clock](rules/clock.lua) owns the increment, the pawn and capture resets and the draw threshold. |

A named Lua definition and a recorded application answer different questions. In v6, promotion is visible as the Moved choice and a kind write. It has no separate Promote occurrence. Several queries are visible by program name without a corresponding symbol record.

## Position identity and save compatibility

This example uses **chess-v6**. Its rule catalog includes the declared range for pawn advances. A unit keeps its starting square number as its match-local ID even when another occupant takes that square. Empty squares use zero. Promotion retains the unit. A move links to the selected movement event when applicable, and an en passant capture links back to the step that granted it. An en passant right supplied by an initial FEN has no previous event.

The [Capture rule](rules/capture.lua) reads the displaced square as Transfer begins. If occupied, it publishes Captured under the same Move as Moved. In the Inspector follow Move → Transfer → Captured and open Application to identify the rule. The [clock](rules/clock.lua) responds to this fact. The fact records the two unit IDs, the victim’s original kind and side, the source, the destination, the victim’s square and the movement step when present. This also covers en passant and promotion captures. The public `captures` history and the submitting player’s receipt use the same fact. Failed moves roll back the fact with the board changes.

[Chess](game.lua) resumes only saves from the current format. An older format returns a format error and leaves the saved game untouched.

## Follow e2 to e4

Start with [main.lua](main.lua) and [game.lua](game.lua). These declare the application and its chess policies. [QNTK](../../docs/quickstart.md) opens and manages the local match. The same game files work in a separate repository using `/path/to/QNTK/bin/qntk run .`.

1. **Strata** opens [the chess rulebook](rules/game.lua). [Movement](rules/movement.lua) supplies possible destinations. The final king safety guard runs after applying each candidate, so a move exposing the king rolls back.
2. **Porta** binds a human to each side. [The surface](surface.lua) publishes the board and history, and proposes moves for the active side. Strata checks them before the client receives its decision. One route contains `from=15` and `to=31`, the [square IDs](rules/board.lua) for e2 and e4.
3. **Forma** draws 64 [square buttons](ui/board.lua). The [selection model](../../libs/forma/forma/standard/input/selection/model.lua) preserves each original choice. The [input handler](ui/input.lua) selects the destinations for e2. Clicking e4 submits the original route. The interface never calculates pawn movement.
4. **Memoria** saves the accepted Strata session. The match then asks Black's client for its decision. If saving fails, the match switches back to the pre-move fork and reports the failure. On restart the same checkpoint restores the board and move history.

The screen receives scoped controls from QNTK. Its input handler passes the chosen row to `match:preview(route)` on hover and `match:play(route)` on click. Read [the benchmark](../../docs/chess-benchmark.md) to see which responsibilities moved out of the application.

## Check it without a window

```sh
./examples/chess/run.sh --test
```

[The tests](tests/run.lua) exercise move counts, castling, en passant, endings, replay, resume and competing writes. [The guide tests](tests/guide.lua) cover pins, threats, previews and undo. [The input test](tests/screen.lua) drives the mounted Forma board, including hover, switches and underpromotion. Tests use an in-memory store by default.

This is local casual play. It recognizes checkmate, stalemate, common insufficient-material draws and an automatic draw after 100 half-moves without a pawn move or capture. Repetition claims, clocks, AI and networking are outside the example.
