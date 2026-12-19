# Work and acceptance

[Current direction](README.md) · [Goals](goals.md) · [Evidence](evidence.md)

The [Strata authoring review](../libs/strata/engineering/audit/ownership.md#authoring-coverage) extends the existing owner matrix. See [verification and open work](evidence.md#strata-authoring) for the December 18 pass. Use the consumer examples to judge how much work each declaration still leaves to the author.

The ordering reflects the December 17 review. Close a claim only for the paths tested. A passing example can coexist with an open general guarantee.

| Order | Owner and guarantee | Acceptance case | State |
| --- | --- | --- | --- |
| 1 | Game composition · act on the successful application | A capture with the same rank displacement as a double advance cannot grant vulnerability. Test both sides, capture, expiry and a rejected move. | Verified in chess |
| 2 | QNTK authoring · account for the input once | A converting check runs once. A changed use, unknown option or extra argument fails. Check inherited, nested and repeated uses. | Verified for constructed uses |
| 3 | Game assembly · retain the Strata catalog | Inspect the same declared pieces and ordered uses in a live and reopened game. Refuse incompatible saves safely. | Verified in chess |
| 4 | QNTK and game · connect inputs to actual results | Skip one of two equal calls. Inspect the surviving site's declared argument, the operand it supplied and its actual outcome through Strata. | Verified for bound integer reads and pawn facts |
| 5 | Interaction · bind displayed meaning to issued choice | Swap the displayed coordinates on two live rows. Refuse a mismatch before preview and submission. Retire child rows after undo or replacement. | Verified for local decisions |
| 6 | Match · recover from failure during recovery | Make a callback fail both after submission and during rebinding. Preserve the prior checkpoint and retire inconsistent controls. Verify successful recovery and ordinary save conflicts. | Verified for local rebind failure |
| 7 | Game · distinguish individual pieces | Follow two identical pieces through movement, capture, promotion, castling, undo, replay and reopening. A vacated square can receive a different occupant. | Verified for initial chess occupants |
| 8 | Authoring · typed declaration inputs | Bind a bounded integer once. Reuse it in one fixed-plus-variable charge and a later effect. Check invalid, unaffordable, adjusted and zero values, then recover queued work. | Verified for queued resource payments |
| 9 | Match · follow an accepted input to visible outcomes | Return the submitting participant’s published rows for the producing revision. Check repeats, handoff, hidden and empty results, rejection, save conflict, undo and reopening. | Verified for opted-in local histories |
| 10 | QNTK and Memoria · upgrade a declared save on open | Restore with the source rules, convert, restore staged bytes with current rules and bind a decision before publication. Reject unknown formats and failed conversions. | Verified with a [pending courier choice](../qntk/tests/migrations.lua) |
| 11 | Authoring and compilation · account for named references | Omit a restriction, substitute a sibling or foreign use, mutate a guard and omit it from the compact body. Allow the parent to build a real predicate. | Verified for declaration references on composed action uses |
| 12 | Bound scalar arguments · distinguish a declared value from a transformed result | Reject a hard-coded charge and an unused argument read. Accept a bound adjustment and recover the original and charged amounts. | Verified for integer slots on executable action uses |
| 13 | Chess authoring · share movement across pieces | Give a rook a slide and an advance to the same square. Only the advance grants a reply. Check both sides, rejected choices, undo, reopen and replay. | [Verified in a headless variant](evidence.md#overlapping-movement-choices) |

## Reliability pass

See [the first pass](evidence.md#movement-and-argument-reliability) for verified boundaries. Use the [manual review](reliability.md) for the reproductions and design constraints. Keep consumers on the producer's contract. Preserve authored offsets and explain competing alternatives.

| Order | Guarantee | Acceptance case | State |
| --- | --- | --- | --- |
| 14 | Consequences follow the selected use | A two-file king leap leaves the corner untouched. A real castle moves the right rook. Exercise competing uses, both sides, undo, restore and replay. | Verified for Travel and Castle on both sides, including rollback |
| 15 | Account for supplied values and contributions | Reject an unused optional 7, a discarded choice value and a dropped guard. Accept absence and bound transformations. | [Verified for executable outputs](evidence.md#composition-outputs) including nested and repeated slots, parent contributions and compact programs. Opaque setup data and execution order remain open |
| 16 | Discoverable public contracts | From the declaration, find an input's domain, defaults, roles, compatibility, result and where dynamic legality is checked. | [Verified for typed action families and named setup checks](evidence.md#declaration-and-composition-checks) |
| 17 | Choice semantics reach the screen | Preview the rook's two choices and a pawn in the same book. Preserve labels, receipts, selection and history. | Verified through the input model, inspector, receipts and restore. Native drawing not reviewed |
| 18 | Reusable alternatives | Verify the common selection and consequence contract in an unrelated game. | [Verified in Relay](evidence.md#declaration-and-composition-checks) |
| 19 | Register content once | Check that each standard piece registers once for placement, play and display. | [Standard roster](evidence.md#declaration-and-composition-checks) |
| 20 | Independent decisions | Combine movement and promotion choices, preserve only legal combinations and resolve each separately. | [Verified on both sides](evidence.md#declaration-and-composition-checks) |
| 21 | Useful conflict diagnostics | Report owner, role, position and offending field or competing uses. Distinguish an unavailable move from ambiguity. | [Verified across composition, publication, native checks and history](evidence.md#application-diagnostics) for repeated actions, competing bindings, field writes and chess assembly. Runtime conflicts outside chess and unbound fragments remain open |
| 22 | Extract a result-dependent composition | Follow the exact strike through prevention, redirection, death and reward before and after extraction. | [Verified in Strata alone](evidence.md#declaration-and-composition-checks) |

## Other open work

[Packet identity](vocabulary/packet.md) · [Strata now follows](../libs/strata/engineering/audit/ownership.md#packet-identity) a declared use through targeting and queued resolution, including interruptions, copies and two work items from one use. [Discard in two roles](../libs/strata/tests/features/payment/costs/contract_discard_roles.lua) now proves independent results and exact payment evidence in standalone Strata. [The Quali and traversal checks](evidence.md#declaration-and-composition-checks) cover the composed ability, restricted player links and trusted Inspector navigation.

| Next question | First proof to seek |
| --- | --- |
| Which branches contain at least one executable completion? | Use the late refusal fixture and a game where the absence of legal replies ends play. Preserve the cost difference between exploring and proving a complete move. |

## QNTK Inspector

Track [QNTK Inspector](../inspector/README.md) alongside the rule work above.

| Next question | First proof to seek |
| --- | --- |
| Can we compare a specific pose before and after an edit? | Scrub the [captured loop](../inspector/README.md#what-loops) without a second gameplay submission. |
| Can an author deliberately change scope? | Show the declaration and every affected use before promoting a single mounted edit to a shared motion. Verify the other squares retain their own overrides. |
| Can the author keep an edit across builds? | Show affected uses and a diff. Apply the approved value to its declared project configuration, reject stale writes and reopen without a local inspector override. |
| Can a game ship without the inspector? | Build from production dependencies with inspector sources and local presets absent. Verify the game runs without inspector modules, callbacks or a companion connection. |

## Ongoing checks

- Extend case 9 to an intervention that changes or prevents one of two identical attempts. A participant should see exactly the permitted causal links. A shared producing revision alone cannot distinguish the attempted and substituted operations.

- Exercise indirect settlement dependencies, composed targeting constraints and arbitrary result consumers as the public surface evolves. Measure retention and replay with a real external catalog before making scale claims.
- Return to language authoring once the declarations it consumes carry the required meaning. Derive the grammar's input and result roles from those contracts. Keep wording and aliases as language data.
