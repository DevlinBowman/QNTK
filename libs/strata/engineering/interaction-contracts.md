# Interaction guarantees and failure reporting

> Historical references to external game files and commands use the original sandbox layout.

**Interaction contract for Strata and its Quali rulebook.** This document assigns ownership and defines acceptance tests. The [current API](../docs/api.md) and [implementation status](progress.md) describe what has shipped in the sandbox.

Strata must enforce the constraints a developer declares and report every detected violation to the trusted caller. The developer defines the valid states and the gameplay response to an unavailable operation. A recovery policy can choose another legal transition. It cannot authorize publication of a state that violates the active contract.

## Who owns each decision?

| Review finding | Default guarantee | Game or host responsibility |
| --- | --- | --- |
| H1 · Impossible required choice | Native execution refuses empty requests and reports the failed requirement. Standard selection builders require a recovery policy for fallible waits. | Quali settles the affected occurrence. The host reports a stalled session when it has complete evidence. |
| H2 · Contradictory location | Native storage checks declared exclusivity, cardinality and live membership on every write path. | Quali declares which roles share one location and which transitions are legal. |
| H3 · Divergent declaration timing | The runtime preserves ordered work, identity, transactions and resumable input. | One Quali coordinator owns declaration and settlement for both authoring formats. |
| M1 · Enemy selection | Rulebook relations check their declared endpoint domains. | Quali supplies the geometric origin and the correct relationship perspective separately. |
| M2 · Missing public Stack information | The viewer exposes detached, explicitly allowed records. | Quali designates the public parts of each occurrence for both players. |
| M3 · Private data in visible IDs | The viewer keeps internal identities private by default. | The host binds visible references to the recipient and match, respecting visibility changes. |

## Shared diagnostic contract

### Separate the input result from the reason

Extend the existing [verdict and submission boundary](../include/strata.h) and [Lua binding](../lua/decisions.lua). Keep the existing verdict meanings and compatible entry points. A successful Pass can settle a failed Ability. The input result and the Ability outcome must both be recoverable.

| Condition | Required behavior |
| --- | --- |
| Invalid input or stale answer | Reject the input. Preserve the current revision and any valid request. Return a stable reason. |
| Ordinary rule refusal | Report the blocking rule and affected parameter where applicable. Commit no changes from the refused operation. |
| Expected requirement unavailable | Report the failed requirement to its declared handler. Record the chosen disposition. A handled case is a gameplay result. |
| Constraint violation or engine fault | Reject the invalid change and roll back its transaction. Return a diagnostic even when rollback succeeds. Never translate a fault into a normal gameplay failure. |
| Confirmed stall | Report the blocked continuation and evidence to the trusted host. Preserve the last valid state. Do not automatically retry, answer, grant priority, discard work or choose a winner. |

**Report at the point of detection.** The owner supplies a stable code, category, operation, stage and relevant structured evidence. The transaction boundary adds the attempted input, revision, commit or rollback result, and valid links to the owning request, work item or occurrence when known. Use a local attempt identifier for rolled-back work. Never return a discarded journal handle as a live reference.

For a choice, include the chooser, required minimum, eligible count and declared recovery policy. For membership, include the constraint name, subject, current claim, proposed claim and rejected write or batch. Include the originating declaration or instruction when available. A message is for people. Control flow must use codes and typed fields.

Return an owned diagnostic through the trusted call boundary independently of the gameplay journal. Preserve the cause when an operation wraps another failure. Probes return per-candidate results without publishing gameplay or raising live-session alarms. Never require log scraping, an installed callback or a second execution to discover the cause. Keep diagnostic retention bounded. Diagnostics must not change replay, random state or legality.

The host may log, break in a debugger, pause, surface a development overlay or apply a declared recovery through the normal command boundary. Public clients receive only game-approved feedback. Hidden card identities, candidate counts, raw arguments and internal failure reasons stay private unless specifically authorized.

### When may Strata call something a hard lock?

| Evidence | Classification and owner |
| --- | --- |
| An empty choice, impossible bounds or fewer distinct candidates than required | The operation is unavailable. The runtime or standard builder reports it immediately. A handler may still settle it. |
| A mandatory wait has no admissible answer and its declared model permits no interrupt, refresh, cancellation, external event or fallback that can release it | The continuation is stalled. The owner that knows all release paths reports a confirmed stall. |
| A nonterminal game has exhausted automatic work, has no pending external wake-up and its complete authoritative route set for every actor contains no viable transition | The game coordinator reports a confirmed session stall. A host with only a partial route set cannot establish this. |
| One viewer has no options, a route fails repeatedly, a budget expires, or a player takes a long time | Insufficient evidence by itself. Report the specific failure or a suspected stall where useful. |

Check at input suspension, after invalidating changes, at settlement and on restore. Validate visible state before handing control back. A failed attempt can strand an earlier revision, so report the failed transition even when the resulting state is unchanged. An advertised route that deterministically fails from the same revision deserves a diagnostic without waiting for a retry loop.

Use the existing authoritative decisions and declared wake-up paths. Do not enumerate arbitrary command arguments, speculate through hidden outcomes for each player, or attempt to prove termination of arbitrary programs.

## H1 · Make unavailable choices explicit

**Strata.** Keep strict low-level choice instructions for proven nonempty pools. In the [standard selection builder](../lua/standard/selection.lua), require a disposition for a fallible choice, including invalidation after suspension. Check cardinality before opening a request and recheck eligibility on resumption. Reject an invalid answer without consuming a valid prompt. If the request itself is no longer viable, run its declared recovery instead of demanding the same impossible answer. A refresh must offer a viable pool or reach another declared outcome.

**Quali.** Use the existing availability and settlement mechanism in [execution](../src/runtime/execute.cpp) and Discard (`games/quali/definitions/rules/cards/zones.lua`). A required Discard payment that cannot be made blocks declaration before spending. For an impossible mandatory Discard encountered during resolution, Quali publishes one terminal Fail. Publish no successful Discard, preserve completed Actions and payment, settle the representing Card once and return control to the Clock. Keep Fizzle for loss of procedural validity, such as an invalidated declared target. A failed guard, arithmetic error or corrupt state must never be caught as an empty choice.

Validate availability before mutating the affected Action. If discovery must follow tentative writes, protect those writes with an atomic boundary. Unwinding an Ability frame alone cannot undo partial writes. A nested failure must reach its designated owner without silently completing a failed Action.

**Acceptance.** Test empty at entry, exhausted by a response, exact forced set, invalidation during a pause and a forged answer. Repeat after restore. Verify the accepted Pass, exactly one settlement, preserved prior effects, no partial transfer and either an actionable next state or a terminal match. Include a different rulebook that explicitly permits skipping an optional choice.

## H2 · Enforce the declared state model

**Strata.** Use the [membership indexes](../src/runtime/storage/membership.cpp) and [atomic batches](../src/runtime/state.cpp). An exclusion group means at most one claim for a member across all participating fields and owners. A separate required-membership declaration means exactly one for subjects in its declared domain and lifetime. Exclusivity alone cannot detect a missing location. Reject conflicting declarations at setup where knowable.

Check the proposed final state of a batch, releasing outgoing claims before testing incoming claims. A transfer or swap may have intermediate staging states. No query, reaction, prompt, checkpoint or player view may observe them. Validate affected claims before publication, including direct trusted writes, nested calls and work resumed from a pause. Rebuild and validate on initial admission and restore. Replay uses the same mutation path. A violation preserves the prior state, indexes, history and revision and returns the conflicting claims to the developer.

**Quali.** Once a physical Card is admitted into play, its location must be exactly one of its legal Zones, Stack transit or Arena. Represent those locations through one canonical membership authority. Derive Arena presence and inverse lookups from it. A Card in transit stays accounted for during targeting and resolution, even after its work leaves the queue. An Arena Ability on an existing Permanent does not transfer its source into transit. Tokens have their own creation and retirement lifetime. Scope this constraint to the applicable entities.

Keep raw entry writes private in Permanents (`games/quali/definitions/rules/permanents/lifecycle.lua`). The exported operation (`games/quali/definitions/rules/actions/interface.lua`) must validate the eligible physical source, transit authority, destination and permitted role. Token creation supplies its own authorized definition and fresh identity. A structurally valid transfer of an ineligible Card still fails the game rule.

**Legitimate overlap.** A unit can occupy a location, be attached to a host and belong to a team. Each relationship answers a different question. A game can deliberately allow multiple memberships by declaring a different cardinality. Historical snapshots and speculative forks describe different states. None requires disabling checks for an exclusive location.

**Acceptance.** Attempt Timeline-to-Arena duplication through an exported Ability and a direct trusted write. Reject both at their respective boundaries. Test a missing claim, valid transfer, swap, rejected batch, token retirement, checkpoint restore and simultaneous attachment. Verify unchanged state after rejection and a diagnostic naming the constraint and both conflicting claims.

## H3 · Give declaration one Quali owner

Keep catalog translation (`games/quali/legacy_import/play.lua`) and standalone authoring (`games/quali/book/compile.lua`) responsible for their source formats. Both supply prepared declarations to one coordinator composed by the shared game (`games/quali/book/rules.lua`). Remove duplicate sequencing as each caller migrates.

Follow Quali's public call order (`quali/docs/intent/gameplay-calls.md`). Check required target feasibility with the selected payment before commitment. Commit applicable Play and Pay, then Push one occurrence. If payment defeats the source, retain Play and Pay, settle before Push and request no target. Otherwise bind declared targets to that occurrence before priority opens. A preselected target is advisory until its proper step. Resolution selections remain at their authored step.

**Acceptance.** Compare Cross Punch through both formats with four Energy available, exactly two remaining and no viable target. Compare ordered calls, costs, Stack identity, outstanding input, priority and disposition at each boundary against independent expectations. Include a private draft, restore between targets and target loss before resolution.

## M1 · Keep geometry and relationship perspective separate

The input builder (`games/quali/book/inputs.lua`) supplies the acting unit for position and facing, and the designated Player for the Enemy relation (`games/quali/definitions/rules/actions/interface.lua`). Declare whether perspective follows live control or a captured controller. Use the same selector for discovery, validation and any required recheck. Reject a known domain mismatch during setup. Preserve runtime checks for dynamic values.

**Acceptance.** Compare a Champion, a deployed agent, a borrowed Ability and a control change. A friendly unit in range remains ineligible. An enemy outside the acting unit's range remains ineligible.

## M2 and M3 · Expose public meaning and protect private identity

**M2.** The Quali board projection (`games/quali/views/board.lua`) owns a shared ordered public Stack view for both clients. Include the visible occurrence, Ability, controller, source, origin and committed public targets. Project from current authoritative work and commitments. Do not expose raw queued arguments or unresolved private selections. Two Lightning Surge declarations with different public second Spots must be distinguishable before an opponent passes.

**M3.** The [bound viewer](../lua/viewer.lua) owns translation between authorized visible references and internal identities. Keep references stable across visible updates and consistent across fields, lists, routes, prompts, previews and receipts. Never expose allocation order or let a guessed reference grant authority. Revoke stale routes, and break identity continuity when game rules conceal it. Preserve internal identity for history and replay.

**Acceptance.** Change only an opponent's hidden Card from one Ability to two. Compare all observable messages under identical public inputs, including IDs, ordering, route availability, failures and previews. No difference may depend on hidden membership. Test authorized reveals, cross-seat submissions, retries and a fresh viewer after restore. Compare visible relationships when opaque references are newly issued.

## Verification order

1. Capture the six cases as failing contract tests. Distinguish native invariants, game outcomes and viewer observations.
2. Add structured diagnostics at existing failure sites. Exercise rollback reporting, handled unavailability and confirmed versus suspected stalls.
3. Enforce location and choice contracts. Move both Quali declaration paths behind one coordinator and correct relation inputs.
4. Complete public Stack projection and private identity handling together. Run paired player transcripts, replay and restore. Measure incremental validation on ordinary writes and large batches.
