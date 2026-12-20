# Evidence and open boundaries

[Current direction](README.md) · [Work](work.md)

## Strata authoring

- **2026-12-19 · Survey** · [Consequence discovery](../libs/strata/engineering/audit/ownership.md#compiled-consequence-discovery) distinguishes a fixed route, selectable sensors and the actual observations of one use. A later route edit invalidates stale readers at admission. Pending work still needs separate attribution.
- [Damage](../libs/strata/tests/features/intervention/proposals/contract_damage_shield.lua) declares its range once. Two fixed applications keep their own sites and actual returns across amendment, replay and restore. A failed parent assembly can be retried.
- [Warehouse](../tests/integration/transfer.lua) declares crates, dependent bays and service codes. The [standalone test](../libs/strata/tests/features/targets/contract_domains.lua) checks partial bindings, short circuiting, zero, empty choices, late refusal and a fourth input.
- [Chess2](../examples/chess2/rules/move.lua) shares the same input domains with the player, command and reply search. [Repetition](../examples/chess2/rules/repetition.lua) declares observations. [Endings](../examples/chess2/rules/endings.lua) supplies precedence, reason and winner. The former candidate adapter and first-promotion shortcut are gone.
- **Open work** includes returning multiple named results from mixed action families, connecting paid and deferred domains without treating them as synchronous, and bounding costs for large sparse products and multiset projections. Keep scene labels and disclosure policy explicit. Review each further change against the [coverage audit](../libs/strata/engineering/audit/ownership.md#authoring-coverage).

## Declaration and composition checks

- **Quali Discard** · The external Quali composition's `tests/discard_roles.lua` pays with one card and suspends for another. Both go through `Operation.DiscardCard`. Only the first result pays the bill. Resubmitting the spent card fails. Restore and replay preserve both physical identities.
- **Traversal** · [Two seats](../libs/strata/tests/features/history/causes/contract_packet_membership.lua) see the same fact with different rights to its enclosing packets. [Copied work](../libs/strata/tests/features/timing/execution/contract_deferred_packets.lua) and [undo](../qntk/tests/decisions.lua) exercise independent links and stale handles. [Inspector](../inspector/tests/relay.lua) follows a retained member back to its opening and application.
- **Compound declarations** · [The fare test](../libs/strata/tests/features/payment/costs/contract_compound.lua) compares the public quote, modifier contribution and debit for a price read from a field. Original and copy resolve in either order after a price change. Both use the paid quantity, including when the optional bonus is absent or zero. Refusal leaves the checkpoint unchanged.
- **Case 19** · [Standalone Chess](../examples/chess/tests/standalone.lua) checks the six [standard pieces](../examples/chess/data/pieces.lua) against their board codes, FEN letters and catalog entries. Extra pieces are outside this check.

- **Packet identity** · [Repeated declarations](../libs/strata/tests/features/timing/execution/contract_repeated_declarations.lua) retain independent requests through reverse-order resolution. [Discard](../libs/strata/tests/features/payment/costs/contract_discard_roles.lua) uses the same operation for a cost and a later effect. [The inspector index](../tests/integration/applications.lua) counts each grouped execution once and includes directly queued uses.

- **Case 16** · [Action roles](../libs/strata/tests/features/authoring/actions/contract_declared_roles.lua) follow optional and explicit zero costs through a conditional reward, refusal, restore and replay. [The inspector](../inspector/tests/relay.lua) also follows the declared setup value, the actual bound rate and its journal entry.
- **Case 20** · [Independent choices](../tests/integration/independent_choices.lua) pairs two valid movement uses with four replacements. An invalid use and an invalid replacement both fail before publication. [Strata alone](../libs/strata/tests/features/player/decisions/contract_player_surface.lua) excludes one dependent pair. [Forma alone](../libs/forma/tests/features/input/actions.lua) skips sole continuations and keeps distinct branches selectable.
- **Case 22** · [An isolated rulebook](../examples/relay/tests/damage.lua) compares direct damage, an embedded strike and a named strike. Full prevention produces no destruction. Redirected overkill rewards only the actual loss. A later hit cannot reuse that receipt.
- **Case 18** · [Relay](../examples/relay/tests/run.lua) compares byte-identical saved histories after list and grouped input. A private interrupt precedes shutdown, then a restored optional response changes the final recipient. The same controls and public histories drive a headless Forma screen.

## Composition outputs

**December 17, 2026 · Case 15.** On ff1d00c a delivery builder returned a refusing guard and a score update. Both an assembler returning just the update and a book installing just the update allowed the score to become 7. The guard had no named input.

The [QNTK test](../tests/integration/outputs.lua) and [direct Strata test](../libs/strata/tests/features/authoring/composition/contract_application_fields.lua) now exercise the same contract. Each returned instruction position binds to the producer. The existing expansion checks and installed instruction walk follow those bindings alongside argument reads. No game-specific field list or persistent result log is involved.

- Dropping a guard during assembly, losing a parent-added step at publication, omitting a compact instruction and reusing one guard for two positions all fail.
- Two catalogs can share one owner, one action and identical site names. A permissive output from one cannot replace a refusal from the other. Changing an instruction and replacing its reference still reports the original slot.
- Wrapping contributions, adding another program and reopening under both tested history modes preserve successful and refused behavior. Rejection leaves the save unchanged. Chess opening and e2–e4 checkpoint bytes matched ff1d00c and restored identically.

**Boundary.** Checked presence does not establish ordering, reachability, exact execution count or semantic equivalence. Plain Lua metadata has no inferred executable obligation. Keep those policies explicit until the relevant definitions can express them.

## Application diagnostics

**December 17, 2026 · Case 21.** The original builder message named a site, but the structured report omitted it. A native error on a field write had no call edge. Both paths now resolve the registered application. The author supplies no second list of sources.

- [Delivery](../tests/integration/diagnostics.lua) repeats one Carry with equal arguments, swaps the program order and skips the first authored use. Builder, derivation, mutation, discarded input and publication failures identify the responsible use. A bad call signature reports the same site and argument as the corrected execution, restore and replay. A bad field write retains the use without creating a call. Changing its site after publication fails verification.
- [Binding conflicts](../libs/strata/tests/features/authoring/composition/contract_applications.lua) identify the attempted claim and the existing one. A failed claim leaves the original binding intact. Nested expansion keeps the inner failure and the calling sites. [Chess](../tests/integration/castling.lua) checks the owner, movement site and action when a misspelled contribution fails during assembly.
- With the same native library and current chess declarations, pre-change and updated Lua produced identical checkpoint bytes at the opening (17,371 bytes) and after e2–e4 (27,835 bytes). Both earlier checkpoints restored and saved identically. This compares two generated positions, independent of player storage.

**Boundary.** This covers checks that have an application to identify. A free-standing fragment or an invalid declaration before a use exists can lack a site. See [composition outputs](#composition-outputs) for the extension beyond checked arguments. Participant disclosure and live rule refusals have separate contracts.

## Movement and argument reliability

**December 17, 2026 · Cases 14–17 and 21.** The [review](reliability.md) covers the initial failures. This pass used the QNTK working tree based on 948cabf, including the neighboring input and presentation changes.

- [Travel and Castle](../tests/integration/castling.lua) can share a two-file displacement. The king declares both. Only Castle supplies the companion transfer. A bishop on h1 or a8 stays put on Travel. Reversing the alternatives and explicitly selecting either one keeps the correct occupants through undo, reopening and replay. A refusing step rolls back the entire move. A misspelled contribution fails during assembly.
- Competing automatic uses now fail with their owner, sites and action names. The same Strata predicates drive eligibility and conflict detection. The host receives the original cause at initial binding. A later conflict during handoff goes to the trusted diagnostic callback. The previous state is restored, the old row expires and the failed move is absent on reopen.
- [Signed offsets](../tests/integration/offsets.lua) exercise a diagonal, an asymmetric leap, half-turn orientation, a blocked intermediate cell and invalid grid bounds. [Rook choices](../tests/integration/movers.lua) reach the working input model and preview inspector alongside ordinary pawn moves. This checks headless controls. No desktop session or player save was used.
- [Scalar checks](../tests/integration/scalars.lua) reject unconsumed required, defaulted, optional and homogeneous enumerated inputs. Explicit zero and false count. Omission, transformed numeric operands and replay are covered. Constructors expose their checked input descriptions. Opaque validators, structured data, arbitrary builder outputs and cross-field rules still require separate evidence.
- The former chess converter used frozen v1 and v2 readers. A separate 91,063-byte v2 checkpoint created before editing included e1–g1. It restored byte-identically with the old reader and reopened as v3 with the rook's original unit on f1 and a Castle event. An independent deterministic comparison checked 939 legal commands across 36 standard positions. Board contents, unit identity, turn, quiet counter and en passant square agreed after each selected command.

The native Strata suite passed all 350 checks. These examples do not establish that any arbitrary pair of rules is conflict-free. The movement guard checks matching alternatives in the positions actually evaluated. It runs before the final king-safety guard.

## Overlapping movement choices

**December 17, 2026 · Case 13.** The catalog rejected a movement list on a rook. Reachability and execution also named the pawn directly. [Dispatch](../examples/chess/rules/movement.lua) now compiles each declared list using the same [application builder](../examples/chess/rules/alternatives.lua). Each owner retains its own scope. The existing route offers choices and Strata checks the full command.

- The [headless variant](../tests/integration/movers.lua) lets the rook slide or leap from d2 to d4. Both moves retain the rook's unit and advance the quiet clock. Only the leap grants c4–d3. After reopening, the pawn's capture consumes the exact rook event. Black has the corresponding choices from d7. Tests cover preview, receipts, undo, expiry, replay, blockers, wrong ranks, pins, invalid options and a separate pawn promotion.
- Two additional in-memory probes reversed the list and removed explicit selection. The grant moved with the advance to the first site. In automatic mode the overlapping move disappeared and the unique slide remained legal.
- The QNTK working tree passed `./tools/check.sh integration`. A standard v2 checkpoint recorded before the change after e2–e4, a7–a6, e4–e5, d7–d5, e5–d6 and b8–c6 matched fresh play, restore and replay byte for byte. A trial extra field on the standard pawn changed the catalog fingerprint. The fifty-move rule remains [chess policy](../examples/chess/rules/clock.lua).

The example uses an isolated in-memory save and QNTK selection. Standard chess keeps its existing UI and move signature. The later [combined case](#declaration-and-composition-checks) exercises both inputs on one piece.

## Bound scalar inputs

**December 17, 2026 · Case 12.** A probe declared `amount=7` but emitted a hard-coded `Charge(3)`. The catalog held 7, the occurrence held 3 and there was no operand read. The [application checks](../tests/integration/applications.lua) now reject the hard-coded call, a copied bare number and a bound read that only reached an unused result. Computing `7 - 4` from the bound amount succeeds. Inspection, restore and replay keep both values.

The check uses the existing literal schema and scalar read paths for checked applications that emit Strata instructions. [Setup arithmetic](../tests/integration/authoring.lua) still works with plain numbers. Executable builders that copied a literal from the use need to [bind the operand](../docs/authoring.md#keep-the-argument-attached-to-its-use). A field with no literal contract and no declaration reference remains outside this guarantee.

## Live motion tuning

**December 17, 2026.** The [inspector](../inspector/README.md) includes a motion editor and a macOS companion. Run `./tools/check.sh inspector` for the headless checks.

The [capture tests](../examples/chess/tests/capture.lua) check the victim, movement evidence, publication, undo, replay and failed king safety. The former chess migration test recovered the en passant victim from v1, v2 and v3 matches. The frozen v3 reader produced the same checkpoint bytes as the previous rulebook after five moves ending in en passant.

The [outcome navigation test](../inspector/tests/outcomes.lua) opens both ends of a move and follows the same nested capture to its square and movement step. [Selection](../inspector/tests/selection.lua) exercises two named motions on one visit, a recent play and explicit replay of the other motion. These checks run headlessly.

- [Motion](../inspector/tests/motion.lua) uses the same bounce twice in a leap. Lua 5.5 and LuaJIT check independent uses, invalid edits, reset, stale visits and a Memoria preset conflict on the memory backend.
- [Chess](../inspector/tests/chess.lua) drives a rejected drop through the mounted board. An in-flight bounce kept its original height of 6. The next reached 12 and reset returned to 6. The neighboring square, match checkpoint and public decision stayed unchanged.
- A LuaJIT probe with a fresh temporary disk store saved impact amount 0.3 and landing height 12. A new store recovered both values, published an empty reset and refused a stale writer.
- The full headless chess suite passed through a temporary SDK root containing the launcher, QNTK runtime and its four library directories, with no developer directory. This exercised source loading. Release packaging still needs its own check.

The macOS [companion](../inspector/README.md#open-the-companion-window) uses the same session. The [headless launcher](../inspector/tests/launch.lua) checks picking, changing a value, reopening and losing the peer. [Panel checks](../inspector/tests/window.lua) exercise real Forma slider capture, typed input, folding and reset. The [transport check](../inspector/tests/connection.lua) exercises partial frames, a stalled reader and a separate LuaJIT child on macOS.

A temporary chess game and its companion launched in native LÖVE. The companion reported ready and displayed the initial session. The two-process headless check then exercised the complete input path from a simulated Option-click on e2 through a numeric entry in the companion to height 12 in the game. A separate disk check recovered height 12 in a fresh inspector.

The [loop check](../inspector/tests/loop.lua) arms the inspector before one rejected drop. Successive passes start at the same pose and reach landing heights of 6, 12 and 6. Stop and restart preserve the checkpoint and decision. Closing the companion stops preview and advancing the match discards the capture. Panel tests check pending and accepted values during a continuous drag and require Return for a typed draft.

The [inspection checks](../inspector/tests/inspection.lua) use the live chess board to verify the e2 label, parent and sibling navigation, overlay counts, screen coordinates, participant data, playback nodes and unchanged match. The [panel fixture](../inspector/tests/window.lua) updates a value without remounting its control. In a self-closing native test both Cocoa views returned true for `acceptsFirstMouse:`. The temporary game used F2 and a simulated click to select e2 and rendered all three tabs. No physical pointer input was sent.

The [Strata companion check](../inspector/tests/strata.lua) follows a picked square, a typed reference, declarations, catalog records, a nested validation call, effects and a field write through the host channel. It compares the checkpoint and decision before and after browsing and rejects a stale navigation request after undo. The [live lookup contract](../libs/strata/tests/features/state/indexes/contract_search.lua) covers retirement, independent forks, creation and restore. The panel fixture exercises resizing, history navigation and both new tabs headlessly. The earlier native check covered the original three tabs.

The [linked inspection check](../inspector/tests/focus.lua) uses a simulated pointer on the in-memory chess fixture. It maps object #3 to a1, reveals e8 in the continuous object list, rejects an old hover and follows links across UI and Strata. The [panel test](../inspector/tests/tree.lua) exercises linked highlights, scroll restoration and ancestor navigation under Lua 5.5 and LuaJIT. A single temporary native LÖVE window rendered detached views of the call tree, object list, occurrence fields and motion controls. The layout refinements after that visual review were checked headlessly.

The [scroll test](../inspector/tests/scroll.lua) moves through 1,000 rows by wheel and scrollbar, opens the last row, returns to the same position, and checks stale range requests. The [chess inspector](../inspector/tests/strata.lua) checks the names of both players and reaches h8 in the same list as a1.

This covers one mounted visit. Scrubbing, shared edits, project writeback and a packaged distribution remain open.

## Named inputs in composed actions

**December 17, 2026 · Case 11.** The [structured input probe](#structured-input-probe) now fails during composition. The owner already links each declaration once per position. The [field checks](../libs/strata/lua/standard/symbols/fields.lua) follow those references into derived instructions. The [authoring guide](../docs/authoring.md#bind-a-named-input-to-an-instruction) covers definition builders and parent assembly.

- [Repeated conditions](../tests/integration/restrictions.lua) exposed three distinct losses. A builder read the reference and ignored it. An assembler dropped the second list item. A caller installed the first application's guards twice. Using an identically named owner from another book also failed after switching from text paths to actual owner handles and reference indices.
- [Compact program](../libs/strata/tests/features/authoring/composition/contract_application_fields.lua) initially admitted actor 2 in replay while inspection refused it. Publication now checks both instruction streams. Both modes reject the actor, accept actor 1 and restore the declared link.
- [Pawn](../examples/chess/rules/advance.lua) obtains the starting condition, clear-path check and grant from their declarations. [The parent](../examples/chess/rules/alternatives.lua) binds the attack pattern to its query. A v2 session saved before the edit after e2–e4 restored and replayed byte-identically. The setup evidence adds no journal data or save format change.

The isolated `./tools/check.sh all` run passed 350 Strata tests, the ownership inventory, library suites, integration checks and external chess. The guarantee covers presence of linked instructions. Arbitrary Lua arithmetic, plain configuration fields, branch reachability and the intended semantics of custom adapters still require independent evidence. The session retains its original references and occurrence sites. The detailed instruction checks run during setup.

## December 17, 2026 · Save migration on startup

Case 10 closes a startup failure left open by the earlier manual conversion. [QNTK](../docs/quickstart.md#upgrading-saved-games) uses the game's declared source rules and converter. [Memoria](../libs/memoria/README.md#backups-and-migration) selects the format, stages the conversion under lock and verifies it. The destination rules restore the staged bytes and QNTK binds the first playable page before publication.

The isolated integration suite passed. The retired chess test upgraded an en passant sequence, reopened the same generation and saved the next move. [Courier](../qntk/tests/migrations.lua) preserves a suspended decision and tests refusal, incompatible output, preparation failure and uncertain publication. [Storage tests](../libs/memoria/tests/features/storage/migrations.lua) check full reads, locking and generation safety on Lua and LuaJIT. The desktop callbacks ran twice headlessly against a copied v1 disk save. Only the first launch advanced the generation.

## December 17, 2026 · Participant outcomes

Case 9 passed `./tools/check.sh integration` in an isolated build on the QNTK working tree based on `0b389c9`. The [match](../qntk/qntk/session/match.lua) returns the accepted Porta receipt after successful publication and storage. The [Strata receipt projection](../libs/strata/lua/viewer/receipts.lua) selects from the submitting viewer's already presented rows using the Strata occurrence revision. The only persistent history remains with Strata. See [public API](../docs/quickstart.md#inspecting-accepted-results).

- [Two seats](../tests/integration/outcomes.lua) see different rows. The submitter gets two equal results with distinct opaque references, the next player gets a different result and a later empty submission picks up neither. Presentation can hide rows. Failed projection rolls back before saving. Reopening rebuilds references.
- [Courier](../qntk/tests/matches.lua) distinguishes the dispatch that opened the question from the answer that produced the delivery, even after reopening. A save conflict yields no success receipt. [Transfer](../tests/integration/transfer.lua) checks preview isolation and published reference translation through input.
- The first external chess run exposed an absent step on knight moves. The [corrected projection](../examples/chess/surface.lua) follows a recorded step only when present. [Chess](../examples/chess/tests/identity.lua) checks both that absence and the exact pawn site. The external rerun passed.

This proves grouping by producing input for opt-in local projections. Receipts are transient. A later answer or intervention can require a separate permitted traversal of the owner's evidence.

### Structured input probe

An in-memory LuaJIT probe declared `Task.requires = Q.Parameter.many(Q.Parameter.oneOf{Restricted})` with a Strata condition symbol. The builder returned only `a.invoke(Ship)`. Composing a single use with `requires={Restricted}` through `Job.steps` retained the condition in the constructor. Compilation and submission succeeded. Strata recorded one Ship occurrence and neither a value nor a read for `steps.1.requires`.

[Composition](../libs/strata/lua/standard/authoring/definition.lua) currently binds integer literals and checks expansion integrity. [Existing coverage](../tests/integration/applications.lua) proves a particular operand read. Case 11 now distinguishes a dropped named restriction from one lowered into a real predicate or consumed by the enclosing assembler. Reading a Lua field alone cannot show that the restriction affected execution.

## December 17, 2026 · Follow-up

The working tree passed all 349 Strata checks, including the new [detached expansion check](../libs/strata/tests/features/authoring/composition/contract_expansion_snapshots.lua). The library suites, cross-library fixtures, external chess benchmark and documentation checks passed across the verification runs. The external game initially failed during concurrent changes to pickup and rebound. A separate headless external run passed after those changes. No native window was used.

| Work | What establishes it |
| --- | --- |
| 1, 3, 7 | [Both colors of the leap variant](../tests/integration/pawn.lua) cannot borrow the double step's vulnerability. [Chess ownership](../examples/chess/tests/ownership.lua) follows Moved → PawnStep → application, consumed grants, expiry, occupant identity, self-check rollback, promotion, castling, undo and replay. |
| 2, 4 | [Authoring](../tests/integration/authoring.lua) checks extra arguments and integer slots. [Repeated uses](../tests/integration/applications.lua) normalize 2 to 200 once. Two equal amounts produce one call from the second site. Its argument read and explanation survive restore and replay. |
| 5 | [Identity](../examples/chess/tests/identity.lua) swaps only public coordinates between live rows and refuses preview and play. [Courier](../tests/integration/authoring.lua) rejects foreign and expired branches. |
| 6 | [Framework](../qntk/tests/matches.lua) fails a seat callback during publication and rebinding. The old page retires. The trusted session matches its prior checkpoint. Recovery issues a fresh page. |
| 8 | [Bounded X](../tests/integration/inputs.lua) supplies the native signature, range predicate and work arguments. X of 2, base 5, debit 4 and resolved value 2 remain distinguishable. Negative, excessive and unaffordable choices leave the checkpoint unchanged. |

**Compatibility decision.** The original compatibility probe used `chess-v2`. A separate probe opened the earlier v1 rulebook, played e2–e4, a7–a6, e4–e5, d7–d5, e5–d6 and reopened the old memory store. The new reader refused the prior format. The converter resubmitted those moves from the same initial position and verified the board and replay. A separate v2 store reopened byte-identically. The original remained unchanged. This first probe covered explicit conversion. Case 10 above covers automatic startup.

Run `./tools/check.sh integration` for the application examples, `./tools/check.sh strata` for the engine contracts and `./tools/check.sh docs` for local references, including this directory. Use [the isolated build option](../docs/development.md) for concurrent work.

## December 17, 2026 · Baseline

Reviewed the working tree based on `0b389c9`, including local authoring and chess changes. The isolated headless run reported 348 passing Strata tests. Forma, Porta, Memoria, integration, external chess and documentation checks passed. [Development guide](../docs/development.md) documents the runner.

Additional in-memory probes exposed gaps beyond the successful suite.

| Probe | Observation before correction |
| --- | --- |
| Pawn capture offsets changed to ±1 file and two ranks | e2–f4 set e3 as vulnerable. After reopening, d5–e3 removed a rook on e5. Only the straight advance declared the grant. |
| Parameter converts to hundredths | 2 became 200 at construction, 20,000 in the owner and 2,000,000 in the builder. An extra constructor argument vanished. |
| Inspect applications | A shared catalog recorded two Carry sites but no application amounts. The live chess session had no Pawn symbol record. |
| Swap only two rows' public data | Selecting d2–d4 executed e2–e4. The commands themselves remained legal. |
| Seat callback fails throughout recovery | The session advanced to a pending choice while its old page remained visible. |
| Generated candidate reaches a late refusal | The partial branch existed. Preview and submission refused it. No move survived. Complete probing returned zero moves. |

Earlier Strata work demonstrated that a queued integer X can remain 2 with a base charge of 5 and an actual debit of 4. That was a lower-level declaration and resource test. It did not prove support in an external game's named costs or UI.

## Scope of evidence

Headless checks establish behavior for the exercised rulebooks. Native drawing, real remote reconnect after host replacement, arbitrary cross-version migration and the entire external Quali corpus require separate evidence. Keep those claims separate from local replay and fresh-session recovery.
