# Can I write a pawn once?

[Chess benchmark](chess-benchmark.md) · [Composition review](architecture.md#review-a-composition) · [Run the audit](#reproduce-the-observations)

Developer API audit, 17 December 2026. Examined the QNTK working tree based on `0b389c9`, including the current chess, input and identity changes. The findings below describe the baseline before the first [authoring pass](authoring.md). The [current piece declarations](../examples/chess/pieces/standard.lua) use offsets in place of the original direction example, and the reproduction commands at the end check current behavior.

**The biggest gap is between a rule a developer can declare and a choice a player can use.** Strata already distinguishes two uses of a behavior, computes dependent choices and records effects. Porta can navigate those choices. QNTK can safely play and save a complete choice. The developer still has to turn one representation into the other and decide which partial choices lead to legal moves. Chess also loses the identity of the individual pawn before any library sees it.

## What the author should have to learn

The model for ease of use is [the existing application entry point](../examples/chess/main.lua). Supply a game and screen to `qntk.run` and the callbacks work. A piece author should have an equally short path. Open the chess vocabulary, choose its tools and supply the differences that make this piece a pawn.

```lua
local Chess = require("chess")
local Piece = Chess.Piece
local Move = Chess.Move

return Piece "Pawn" {
    appearance = Chess.sprites.pawn,
    movement = {
        Move.Advance {direction = Chess.forward, distance = 1},
        Move.Advance {
            direction = Chess.forward, distance = 2,
            requires = Chess.OnStartingRank,
            through = Chess.Empty,
            grants = Chess.EnPassantVulnerability,
        },
        Move.Capture {pattern = Chess.ForwardDiagonals},
        Move.EnPassant {pattern = Chess.ForwardDiagonals},
    },
    attacks = Chess.ForwardDiagonals,
    promotion = Chess.Promote {
        when = Chess.ReachesFinalRank,
        choices = {Chess.Queen, Chess.Rook, Chess.Bishop, Chess.Knight},
    },
}
```

- **A piece author** chooses appearance, movement, attack pattern and promotion. Removing an option here should finish the change. Adding a second use of an existing tool should preserve both uses.
- **The author of the chess tools** defines what an advance, capture, vulnerable pawn and promotion mean once. The game chooses turn rules, visibility, the board design and save policy. A reusable tool should be as easy to compose from existing tools as a piece is.
- **QNTK** should preserve those references through the libraries, supply the common input and lifecycle behavior and point errors back to the author's declaration. A new piece should require zero edits to command packing, screen handlers, device bindings, history decoding or save code.

The same test applies to someone building a game other than chess. Requiring them to write a private framework before they can define their first tool would move the problem to the vocabulary author.

## What the pawn can use today

| Author's expression | Available today | Where the connection breaks |
| --- | --- | --- |
| `Piece "Pawn"` | Strata [symbols and definitions](../libs/strata/docs/symbols.md) provide named definitions, typed bindings, subtypes, executable builders and dependency inspection. A concept predicate can recognize a pawn. | [Chess](../examples/chess/rules/board.lua) identifies a kind by integer and stores it on a square. The predicate alone supplies neither a whole piece definition nor the identity of an individual pawn. |
| `appearance` | Forma already owns [pixel assets and sizing](../libs/forma/docs/pixel-arena.md), [sheet sequences](../libs/forma/forma/standard/assets/sheets/sequence.lua), components and playback. Chess uses a shared animation phase, shader and sheets. | [Sheet lookup](../examples/chess/ui/pieces.lua) depends on matching kind indices, names and frame offsets. There is no single piece reference connecting the rule definition to its appearance. A headless match must still load without graphics. |
| Two uses of `Advance` | Strata [applications](../libs/strata/docs/symbols.md#preserve-a-composed-use) record each use, parent, role and literal. `S.argument` can connect distance to executable instructions. [Grid movement](../libs/strata/lua/standard/space/movement.lua) uses one permission for displacement and destination filtering. | [Movement](../examples/chess/rules/movement.lua) combines both advances in a boolean expression. It cannot identify which authored use ran. An author currently has to arrange application sites, linking and lowering to retain that information. |
| `direction`, `requires`, `through` | [Directional patterns and grid zones](../libs/strata/docs/standard.md#directional-range) provide facing, projection, cells, occupants and guards. | Chess defines forward for each side, the starting rank and the clear intermediate square. Default movement considers neighbors. A two-step advance needs a candidate two squares away and an explicit crossing rule. General pathfinding would allow the wrong kind of route. |
| `Capture`, `EnPassant`, `attacks` | [Geometry](../examples/chess/rules/geometry.lua) already shares `Attacks` between capture geometry and king danger. A Strata pattern can project a footprint and test membership. | Share the diagonals. Keep attack, eligibility and effect distinct. A pinned pawn still attacks. En passant lands on an empty square and removes a different occupant. A destination's occupancy alone cannot describe capture. |
| `grants` | Strata [bindings](../libs/strata/docs/standard.md#origins-and-lifetimes-of-grants) support origin, subject, cleanup and expiry. | [Chess](../examples/chess/rules/game.lua) retains one en passant square and clears it on the next move. That suffices for current play. To inspect the grant, associate it with the granting advance, vulnerable pawn and reply window. Chess chooses when it expires. |
| `Promote {when, choices}` | [Named alternatives](../libs/strata/docs/standard.md#named-alternatives) support ordered options and a retained pending decision. The current game already previews four complete moves at one destination. | A pending question during resolution changes when the move commits. Preserve preview before commitment and one atomic move. Derive both the accepted set and the public choices from the same authored alternatives, subject to explicit visibility. |

## Three experiments that locate the gaps

### 1. Remove one choice

With a pawn on a7, change only `Board.promotions` in an isolated Lua process before loading the screen. The variant removes queen. A trusted fork tests the same move against Strata independently of the public menu.

| Observation | Current game | Variant |
| --- | --- | --- |
| Offered a7–a8 promotions | 4 | 3 |
| Initial focus | Queen, in scope | Queen, outside scope |
| Queen accepted by the trusted rule | Yes | Yes |

[Validation](../examples/chess/rules/game.lua) accepts the contiguous numeric interval from knight through queen. The [surface](../examples/chess/surface.lua) recognizes the last rank again using square IDs. The [panel](../examples/chess/ui/panel.lua) iterates the global list. [Input](../examples/chess/ui/input.lua) builds a scope from that list and always chooses queen as home. The original game agrees by construction. The variant exposes separate sources of truth. No player submitted an unissued choice.

A game may deliberately hide a legal option. Keep that disclosure decision explicit. The panel and focus should follow the ordered options actually offered for this move, with a preferred default only when available. The rule should check membership in the declared set.

### 2. Follow a generated choice

A 3×3 fixture gives a single pawn an identity, a one-step advance and a destination selector anchored to that pawn. Both paths use the same Strata command. Each match gets its own in-memory Memoria backend.

| Observation | Generated branch | Complete proposal supplied by the host |
| --- | --- | --- |
| Discovery | One action, one selectable pawn, one destination | One complete move |
| Screen | No scoped expansion method. A child obtained from the client is rejected as stale by scoped preview. | Scoped preview succeeds and leaves checkpoint bytes unchanged. |
| Execution | Direct Porta preview and submission succeed in the isolated fixture. | Scoped play succeeds. |
| Reopen | Direct client submission skipped QNTK checkpointing. The fresh match has no movement. | Unit 2 moved from (2, 1) to (2, 2). The restored event retains that unit. The old row is refused. |

[Strata targets](../libs/strata/docs/targets.md) and [Porta's client](../libs/porta/porta/client/facade.lua) already handle dependent roles. [Porta's menu](../libs/porta/porta/client/decisions/menu.lua) can even do this through [custom Forma controls](../libs/porta/tests/integration/forma/controls.lua). [Porta’s page](../libs/porta/porta/client/decisions/page.lua) recognizes its issued rows, including children. QNTK’s [screen controls](../qntk/qntk/session/match.lua) expose `:choices(row)` on that page. [Forma’s selection model](../libs/forma/forma/standard/input/selection/model.lua) consumes complete rows with scalar source, target and optional choice keys.

A game using nested choices must still retain the parent roles as the user navigates. Direct submission is a diagnostic here. It skips publication, failure handling and undo as well as saving.

### 3. Reject the move after displacement

The fixture adds a deliberately failing final guard to stand in for the timing of the king-safety check. The generated branch still offers one destination. Porta refuses preview and submission. No movement survives. The complete proposal, probed as a command, yields **zero** routes.

[Generated offers](../libs/strata/lua/standard/targets/request.lua) use an admission query. The [viewer](../libs/strata/lua/viewer_input.lua) can instead probe the whole command for a complete candidate. These answer different questions. An expandable option may have no successful completion. [Chess adjudication](../examples/chess/rules/result.lua) uses the absence of legal replies for mate and stalemate. [Mobility](../examples/chess/ui/guide.lua) also counts complete moves.

For chess, certify complete moves against the full transaction before publishing mobility or deciding the game has ended. Preserve the final guard and rollback. For games with hidden information, respect their offer policy. Automatically probing private conditions and revealing the result would leak information.

## What to keep and what to connect

**Strata owns declaration, validation, execution and evidence.** The current game already runs a single transaction, including self-check rollback. Use [named command inputs](../libs/strata/docs/players.md) and read `session:occurrence(event).inputs` on the trusted host. The experiment read `source`, `target`, `piece` and `promotion` directly. Today's surface decodes four positional slots. Mark public roles once and translate references at the viewer boundary. Never publish every argument by default.

**Porta owns the participant's permission.** Keep the exact row through expansion, preview and play. Preserve the difference between exploring before commitment and answering an already pending question. [Existing framework tests](../qntk/tests/matches.lua) cover pending answers and their recovery. A fresh decision must retire every old branch and held gesture.

**Forma owns the rendered target and interaction.** [Board buttons](../examples/chess/ui/board.lua), [animation](../examples/chess/ui/screen.lua) and [shared input intents](input.md) already work together. Project public piece identity, mobility, danger and the current choice into the component. Chess chooses the outline, silhouette, frame and layout. Replacing the sprite should change both piece and projection without affecting legality. A blocked piece must remain inspectable.

**Memoria owns durable publication.** The [Strata adapter](../libs/memoria/memoria/strata.lua) already streams checkpoints. [Match storage](../qntk/qntk/session/storage.lua) restores against the supplied rulebook. Save the authoritative state once. Recreate live permissions, focus and rendering after reopening. Adding unit fields or [catalog records](../libs/strata/docs/symbols.md#setup) can invalidate existing checkpoints. The chess example supports the current format only. Check that a compatible save reopens and an incompatible one stays untouched. This audit used memory only.

**QNTK owns the connections.** Preserve the difference between the Pawn definition, the two-step use of Advance, the particular pawn, its square, a player's current permission and the resulting facts. Today `Transfer` copies a kind and side between squares. The recorded `piece` is a kind. Two pawns of the same side therefore lack independent durable identities. Chess must decide whether promotion changes the same unit or creates a successor with a recorded relationship.

The [viewer receipt](../libs/strata/lua/viewer.lua) records submission ID, revision and optional outcome. QNTK returns success after saving. A delivery receipt alone cannot identify every resulting fact. Follow authorized rule evidence from invocation to zero, one or many outcomes, including intervened actions. Matching coordinates or reading the latest event cannot prove cause.

**Follow-up, December 17.** [Current evidence](../current/evidence.md) records the later occupant, migration and application tests. [Receipt projections](quickstart.md#inspecting-accepted-results) now connect a submission to its visible history rows for the accepted revision. A game that needs to explain an intervention or delayed outcome must still expose the permitted causal links.

## Recommended order for developer API work

1. **Start with promotion in the existing game.** Express the predicate and ordered alternatives once. Use the same membership for validation and candidate production. Drive presentation and focus from issued choices. Read named evidence. Demonstrate removing queen and reordering the rest without changing input, rendering, or history code. This isolates avoidable example work before extending any library.
2. **Prove one reusable action through QNTK.** Use existing Strata declarations and Porta choices. Let the author identify the public roles once. Preserve the exact issued move for preview, execution, recovery and inspection. Check both full legal moves and expandable offers. Repeat with [courier dispatch](../examples/strata/courier/dispatch.lua) to keep pawn vocabulary out of the SDK.
3. **Prove composition and durable identity.** Give two pawns and the two advance uses independent identities. Disable only the double step. Ordinary advances, attacks and other pieces must still work. Trace a legal double step, its one-reply vulnerability, capture or expiry, undo and reopen. Reject self-check without a retained move or grant. Settle checkpoint compatibility before replacing the board representation.

The developer-facing test is whether someone can write a second piece from the first example. They should find the allowed fields, defaults, one working example and the reason an invalid combination failed beside the tool they used. An invalid distance should identify Pawn, the particular Advance and its distance. No knowledge of graph paths, route packing or journal offsets should be needed.

## Reproduce the observations

Run the [headless audit](../tools/audits/pawn.lua) from the QNTK root with a current native build. Each command exits after printing observations. The variant now removes the double step and allows only knight and rook by changing the in-process pawn declaration. Both the rules and screen must follow. The generated branch now uses scoped expansion and checkpoints through QNTK. The late refusal still distinguishes admission from execution.

```sh
luajit tools/audits/pawn.lua
luajit tools/audits/pawn.lua chess
luajit tools/audits/pawn.lua variant
```

The fixture isolates a single displacement and the timing of a late refusal. It does not implement a chess rulebook. The [chess benchmark](chess-benchmark.md#reproduce-the-measurement) covers actual play, device equivalence, animation and recovery. Relevant independent checks cover [repeated uses](../libs/strata/tests/features/authoring/composition/contract_applications.lua), [executable arguments](../libs/strata/tests/features/authoring/composition/contract_execution_fidelity.lua), [named options](../libs/strata/tests/features/player/prompts/contract_options.lua), [grants](../libs/strata/tests/features/intervention/bindings/binding_origin.lua), [patterns](../libs/strata/tests/features/space/patterns/pattern.lua), [target assembly](../libs/strata/tests/features/authoring/composition/declaration_assembly.lua) and [resuming a choice](../tests/integration/continuation.lua).
