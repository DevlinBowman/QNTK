# Evidence and open boundaries

[Current direction](README.md) · [Work](work.md)

## Application diagnostics

**December 17, 2026 · Case 21.** The original builder message named a site, but the structured report omitted it. A native error on a field write had no call edge. Both paths now resolve the registered application. The author supplies no second list of sources.

- [Delivery](../tests/integration/diagnostics.lua) repeats one Carry with equal arguments, swaps the program order and skips the first authored use. Builder, derivation, mutation, discarded input and publication failures identify the responsible use. A bad call signature reports the same site and argument as the corrected execution, restore and replay. A bad field write retains the use without creating a call. Changing its site after publication fails verification.
- [Binding conflicts](../strata/tests/features/contract_applications.lua) identify the attempted claim and the existing one. A failed claim leaves the original binding intact. Nested expansion keeps the inner failure and the calling sites. [Chess](../tests/integration/castling.lua) checks the owner, movement site and action when a misspelled contribution fails during assembly.
- With the same native library and current chess declarations, pre-change and updated Lua produced identical checkpoint bytes at the opening (17,371 bytes) and after e2–e4 (27,835 bytes). Both earlier checkpoints restored and saved identically. This compares two generated positions, independent of player storage.

**Boundary.** This covers checks that have an application to identify. A free-standing fragment or an invalid declaration before a use exists can lack a site. A generic assembler can still silently discard a contribution outside Strata's checked arguments. Case 15 remains open. Participant disclosure and live rule refusals have separate contracts.

## Movement and argument reliability

**December 17, 2026 · Cases 14–17 and 21.** The [review](reliability.md) covers the initial failures. This pass used the QNTK working tree based on 948cabf, including the neighboring input and presentation changes.

- [Travel and Castle](../tests/integration/castling.lua) can share a two-file displacement. The king declares both. Only Castle supplies the companion transfer. A bishop on h1 or a8 stays put on Travel. Reversing the alternatives and explicitly selecting either one keeps the correct occupants through undo, reopening and replay. A refusing step rolls back the entire move. A misspelled contribution fails during assembly.
- Competing automatic uses now fail with their owner, sites and action names. The same Strata predicates drive eligibility and conflict detection. The host receives the original cause at initial binding. A later conflict during handoff goes to the trusted diagnostic callback. The previous state is restored, the old row expires and the failed move is absent on reopen.
- [Signed offsets](../tests/integration/offsets.lua) exercise a diagonal, an asymmetric leap, half-turn orientation, a blocked intermediate cell and invalid grid bounds. [Rook choices](../tests/integration/movers.lua) reach the working input model and preview inspector alongside ordinary pawn moves. This checks headless controls. No desktop session or player save was used.
- [Scalar checks](../tests/integration/scalars.lua) reject unconsumed required, defaulted, optional and homogeneous enumerated inputs. Explicit zero and false count. Omission, transformed numeric operands and replay are covered. Constructors expose their checked input descriptions. Opaque validators, structured data, arbitrary builder outputs and cross-field rules still require separate evidence.
- [Migration](../examples/chess/tests/migration.lua) uses frozen v1 and v2 readers and the existing converter. A separate 91,063-byte v2 checkpoint created before editing included e1–g1. It restored byte-identically with the old reader and reopened as v3 with the rook's original unit on f1 and a Castle event. An independent deterministic comparison checked 939 legal commands across 36 standard positions. Board contents, unit identity, turn, quiet counter and en passant square agreed after each selected command.

The native Strata suite passed all 350 checks. These examples do not establish that any arbitrary pair of rules is conflict-free. The movement guard checks matching alternatives in the positions actually evaluated. It runs before the final king-safety guard.

## Overlapping movement choices

**December 17, 2026 · Case 13.** The catalog rejected a movement list on a rook. Reachability and execution also named the pawn directly. [Dispatch](../examples/chess/rules/movers.lua) now compiles each declared list using the same [application builder](../examples/chess/rules/alternatives.lua). Each owner retains its own scope. The existing route offers choices and Strata checks the full command.

- The [headless variant](../tests/integration/movers.lua) lets the rook slide or leap from d2 to d4. Both moves retain the rook's unit and advance the quiet clock. Only the leap grants c4–d3. After reopening, the pawn's capture consumes the exact rook event. Black has the corresponding choices from d7. Tests cover preview, receipts, undo, expiry, replay, blockers, wrong ranks, pins, invalid options and a separate pawn promotion.
- Two additional in-memory probes reversed the list and removed explicit selection. The grant moved with the advance to the first site. In automatic mode the overlapping move disappeared and the unique slide remained legal.
- The QNTK working tree passed `./tools/check.sh integration`. A standard v2 checkpoint recorded before the change after e2–e4, a7–a6, e4–e5, d7–d5, e5–d6 and b8–c6 matched fresh play, restore and replay byte for byte. A trial extra field on the standard pawn changed the catalog fingerprint. The fifty-move rule remains [chess policy](../examples/chess/rules/clock.lua).

The example uses an isolated in-memory save and QNTK selection. Standard chess keeps its existing UI and move signature. One player choice can select a movement or a promotion. Defining both on the same piece fails at assembly. A custom board UI and simultaneous independent choices remain untested.

## Bound scalar inputs

**December 17, 2026 · Case 12.** A probe declared `amount=7` but emitted a hard-coded `Charge(3)`. The catalog held 7, the occurrence held 3 and there was no operand read. The [application checks](../tests/integration/applications.lua) now reject the hard-coded call, a copied bare number and a bound read that only reached an unused result. Computing `7 - 4` from the bound amount succeeds. Inspection, restore and replay keep both values.

The check uses the existing literal schema and scalar read paths for checked applications that emit Strata instructions. [Setup arithmetic](../tests/integration/authoring.lua) still works with plain numbers. Executable builders that copied a literal from the use need to [bind the operand](../docs/authoring.md#keep-the-argument-attached-to-its-use). A field with no literal contract and no declaration reference remains outside this guarantee.

## Named inputs in composed actions

**December 17, 2026 · Case 11.** The [structured input probe](#structured-input-probe) now fails during composition. The owner already links each declaration once per position. The [field checks](../strata/lua/standard/symbols/fields.lua) follow those references into derived instructions. The [authoring guide](../docs/authoring.md#bind-a-named-input-to-an-instruction) covers definition builders and parent assembly.

- [Repeated conditions](../tests/integration/restrictions.lua) exposed three distinct losses. A builder read the reference and ignored it. An assembler dropped the second list item. A caller installed the first application's guards twice. Using an identically named owner from another book also failed after switching from text paths to actual owner handles and reference indices.
- [Compact program](../strata/tests/features/contract_application_fields.lua) initially admitted actor 2 in replay while inspection refused it. Publication now checks both instruction streams. Both modes reject the actor, accept actor 1 and restore the declared link.
- [Pawn](../examples/chess/rules/advance.lua) obtains the starting condition, clear-path check and grant from their declarations. [The parent](../examples/chess/rules/alternatives.lua) binds the attack pattern to its query. A v2 session saved before the edit after e2–e4 restored and replayed byte-identically. The setup evidence adds no journal data or save format change.

The isolated `./tools/check.sh all` run passed 350 Strata tests, the ownership inventory, library suites, integration checks and external chess. The guarantee covers presence of linked instructions. Arbitrary Lua arithmetic, plain configuration fields, branch reachability and the intended semantics of custom adapters still require independent evidence. The session retains its original references and occurrence sites. The detailed instruction checks run during setup.

## December 17, 2026 · Save migration on startup

Case 10 closes a startup failure left open by the earlier manual conversion. [QNTK](../docs/quickstart.md#upgrading-saved-games) uses the game's declared source rules and converter. [Memoria](../memoria/README.md#backups-and-migration) selects the format, stages the conversion under lock and verifies it. The destination rules restore the staged bytes and QNTK binds the first playable page before publication.

The isolated integration suite passed. [Chess](../examples/chess/tests/migration.lua) upgrades an en passant sequence, reopens the same generation and saves the next move. [Courier](../tests/integration/migrations.lua) preserves a suspended decision and tests refusal, incompatible output, preparation failure and uncertain publication. [Storage tests](../memoria/tests/migrations.lua) check full reads, locking and generation safety on Lua and LuaJIT. The desktop callbacks ran twice headlessly against a copied v1 disk save. Only the first launch advanced the generation.

## December 17, 2026 · Participant outcomes

Case 9 passed `./tools/check.sh integration` in an isolated build on the QNTK working tree based on `0b389c9`. The [match](../qntk/session/match.lua) returns the accepted Porta receipt after successful publication and storage. The [join](../qntk/session/receipt.lua) selects from the submitting viewer's already presented rows using the Strata occurrence revision. The only persistent history remains with Strata. See [public API](../docs/quickstart.md#inspecting-accepted-results).

- [Two seats](../tests/integration/outcomes.lua) see different rows. The submitter gets two equal results with distinct opaque references, the next player gets a different result and a later empty submission picks up neither. Presentation can hide rows. Failed projection rolls back before saving. Reopening rebuilds references.
- [Courier](../tests/integration/framework.lua) distinguishes the dispatch that opened the question from the answer that produced the delivery, even after reopening. A save conflict yields no success receipt. [Transfer](../tests/integration/transfer.lua) checks preview isolation and published reference translation through input.
- The first external chess run exposed an absent step on knight moves. The [corrected projection](../examples/chess/surface.lua) follows a recorded step only when present. [Chess](../examples/chess/tests/identity.lua) checks both that absence and the exact pawn site. The external rerun passed.

This proves grouping by producing input for opt-in local projections. Receipts are transient. A later answer or intervention can require a separate permitted traversal of the owner's evidence.

### Structured input probe

An in-memory LuaJIT probe declared `Task.requires = Q.Parameter.many(Q.Parameter.oneOf{Restricted})` with a Strata condition symbol. The builder returned only `a.invoke(Ship)`. Composing a single use with `requires={Restricted}` through `Job.steps` retained the condition in the constructor. Compilation and submission succeeded. Strata recorded one Ship occurrence and neither a value nor a read for `steps.1.requires`.

[Composition](../qntk/authoring/definition.lua) currently binds integer literals and checks expansion integrity. [Existing coverage](../tests/integration/applications.lua) proves a particular operand read. Case 11 now distinguishes a dropped named restriction from one lowered into a real predicate or consumed by the enclosing assembler. Reading a Lua field alone cannot show that the restriction affected execution.

## December 17, 2026 · Follow-up

The working tree passed all 349 Strata checks, including the new [detached expansion check](../strata/tests/features/contract_expansion_snapshots.lua). The library suites, cross-library fixtures, external chess benchmark and documentation checks passed across the verification runs. The external game initially failed during concurrent changes to pickup and rebound. A separate headless external run passed after those changes. No native window was used.

| Work | What establishes it |
| --- | --- |
| 1, 3, 7 | [Both colors of the leap variant](../tests/integration/pawn.lua) cannot borrow the double step's vulnerability. [Chess ownership](../examples/chess/tests/ownership.lua) follows Moved → PawnStep → application, consumed grants, expiry, occupant identity, self-check rollback, promotion, castling, undo and replay. |
| 2, 4 | [Authoring](../tests/integration/authoring.lua) checks extra arguments and integer slots. [Repeated uses](../tests/integration/applications.lua) normalize 2 to 200 once. Two equal amounts produce one call from the second site. Its argument read and explanation survive restore and replay. |
| 5 | [Identity](../examples/chess/tests/identity.lua) swaps only public coordinates between live rows and refuses preview and play. [Courier](../tests/integration/authoring.lua) rejects foreign and expired branches. |
| 6 | [Framework](../tests/integration/framework.lua) fails a seat callback during publication and rebinding. The old page retires. The trusted session matches its prior checkpoint. Recovery issues a fresh page. |
| 8 | [Bounded X](../tests/integration/inputs.lua) supplies the native signature, range predicate and work arguments. X of 2, base 5, debit 4 and resolved value 2 remain distinguishable. Negative, excessive and unaffordable choices leave the checkpoint unchanged. |

**Compatibility decision.** Chess now uses `chess-v2`. A separate probe opened the earlier v1 rulebook, played e2–e4, a7–a6, e4–e5, d7–d5, e5–d6 and reopened the old memory store. The new reader refused the prior format. [Migration](../examples/chess/rules/migrate.lua) resubmitted those moves from the same initial position and verified the board and replay. A separate v2 store reopened byte-identically. The original remained unchanged. This first probe covered explicit conversion. Case 10 above covers automatic startup.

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
