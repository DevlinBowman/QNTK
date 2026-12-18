# Can Strata support a whole design space?

> Historical references to external game files and commands use the original sandbox layout.

**Fundamental completeness audit · 13 December 2026**

[Experiments and observed results](evidence.md) · [Design tests and implementation sequence](design-tests.md) · [Current public API](../../docs/api.md) · [Shared mechanics and overlay ownership](mechanics.md)

[Current ownership audit](ownership.md) applies the later lifetime and observability directive across the engine. The baseline below predates that directive.

**Implementation follow-up.** The findings below record the baseline. [Typed events](../../docs/api.md#evidence-available-inside-rules) now protect I1. [The opt-in rulebook and restricted Ability path](../../docs/rulebook.md) address the first authority and permission cases. The game API (`games/quali/docs/game-api.md`) separates restricted printed effects from trusted orchestration and adds indexed work addressing and recoverable selections. [Progress against the design tests](design-tests.md#implementation-progress) distinguishes tested guarantees from open work.

**Original verdict.** Strata has a credible deterministic execution core. An expert author can already assemble a surprising range of behaviors. The largest gap is the contract between the author of a rule and the author of an Ability that depends on it. Today, both can write programs against the same fields. The game cannot declare which meanings every caller must inherit, which exceptions an Ability may introduce, and which guarantees survive every extension.

A second gap affects all three pillars. Strata can reconstruct many changes, but a position in the journal can silently change its referent during a takeback. A pause can also outlive the conditions that made it answerable. Both problems occurred in small public-API experiments.

## What counts as complete?

Assume a bounded, discrete game with finite definitions at setup, dynamically created instances and bindings, player decisions, hidden information, deterministic chance, sequential or simultaneous consequences and interactions extending across turns. Designers can add new definitions between games. Live play composes admitted definitions and values. Arbitrary native callbacks, unbounded computation and changing the executable during a match fall outside this audit.

For an unfamiliar mechanic, ask these questions in order.

1. Can a rule author define its normal meaning, legal subjects, exceptions and observable consequences once?
2. Can an independent Ability author use or alter exactly the permitted part without copying the rule owner, writing its private fields or changing native code?
3. Can the engine settle every admitted path, preserve the correct identities and explain the result after interruption, restoration and reconstruction?

An isolated positive example answers only the case exercised. The [5,000-definition test](../../tests/features/authoring/catalog/scale.lua) varies one expression family. The duel (`games/quali/docs/coverage.md`) is a useful integration witness. Neither measures interaction diversity. This audit uses source traces, existing tests and [14 additional probes](evidence.md), including 128 executions of a small alternative movement rulebook. It makes no claim of mathematical completeness.

## 1. Interaction model

**Question.** What can be identified, composed, changed, retained and queried without game-specific knowledge?

| Capability | Current evidence | Missing guarantee or distinction |
| --- | --- | --- |
| Identity and lifetime | [Live refs, persistent IDs, creation and retirement](../../src/runtime/state.cpp), [historical inheritance](../../tests/features/state/creation/inheritance.lua) | Only selected dependencies protect retirement. A queued live argument can expire before its procedure body runs (I3). Each dependency needs a declared policy for loss. |
| Value model | [Catalog types](../../src/catalog/admit.cpp) cover integers, booleans, references, identities, reference lists and void. Parameters are named and calls checked. | No reusable record, optional result, typed group of occurrences or refined subject in the public signature. Authors flatten results or allocate ordinary entities. Determine which shapes can compile away and which must persist. |
| Relationships and location | [Zones and relationships](../../docs/standard.md) share ordered membership, capacity, exclusion groups, inverse reads and retirement checks. [Watch](../../lua/standard/watch.lua) uses entities with endpoints. | Links require explicit detach. Link metadata, alternative endpoint loss policies and multi-occupancy space remain open. |
| Atomicity and observation | [Batches](../../src/runtime/state.cpp) read a common baseline. [Transactions](../../src/runtime/transaction.cpp) publish accepted inputs. [Attempts](../../tests/features/settlement/settlement.lua) can isolate explicit denial. | Atomic writes, atomic semantic publication and a multi-input commitment are different guarantees. A pause publishes prior changes. A later failed answer can strand them (I2). |
| Occurrences and causal history | [Named windows and execution ancestry](../../src/runtime/events.cpp), [argument and result reads](../../src/runtime/history.cpp), [copies](../../tests/features/queue/control/work.lua) | A row position can point to a different occurrence after reconstruction (I1). Definition, binding, invocation, work item and result need independently addressable references wherever they survive. |
| Provenance and explanation | [Journal rows](../../include/strata.h) preserve actor, parent, changes and evidence links. | An invocation can explain who wrote a balance. It cannot infer which prior gains funded a later spend. That needs an authored allocation policy. Rule entry alone cannot establish applicability (R5). |
| Pending work and time | [Queue](../../src/runtime/pending.cpp) captures arguments, ownership, origins and a source link. [Nested decisions](../../tests/features/player/prompts/interrupt.lua) restore their frames. | Generic edits address the top item. Withdrawal by source chooses the newest match. Selecting one of several buried siblings, joining independent obligations and resolving simultaneous choices need explicit identities and scheduling policy. |
| Observation and prediction | [Viewer](../../lua/viewer.lua) checks candidate commands on forks and projects selected data. [Randomness](../../src/runtime/collections.cpp) is transactional. | A successful probe may stop at the next prompt. A route or preview can disclose an otherwise hidden fact (I4). The game must distinguish legal now, conditional later, unknown to viewer and forbidden. |
| Bounded execution | [Compiler](../../src/catalog/compile.cpp), [runtime limits](../../docs/api.md#limits), [restore checks](../../src/session/checkpoint.cpp) | Depth and instruction limits stop individual executions. They do not define cycle semantics or guarantee progress across inputs. Storage, fork cost and restore under long histories remain unmeasured here. |

Preserve the immutable catalog, explicit frames, ordered results, transaction boundaries and journal. Extend the native layer when the runtime alone can own a guarantee, especially reference validity during reconstruction, protected mutation, suspension and evidence capture.

## 2. Game definition and rules

**Question.** Can the author define a playable baseline game whose semantics every caller inherits?

| Capability | What works | What still depends on author discipline |
| --- | --- | --- |
| Concepts and roles | [Field declarations and pure queries](../../lua/standard/definition.lua) can encode membership and derived relationships (A3). | One field vocabulary spans all entities. The catalog cannot declare that a subject must satisfy a particular concept, that an association is required, or that a Role is valid only for certain nouns. |
| Canonical action and entry policy | Step (`games/quali/definitions/rules/clock/phases.lua`) owns phase checks and allowances, Move (`games/quali/definitions/rules/arena/move.lua`) owns geometry, occupancy and coordinates. A second caller inherits Move (R1). | A direct write can bypass Move (R2). There is no declared boundary for who may relocate, issue Move, publish its facts or waive a specific rule. |
| Derived decisions | A small rulebook (`tools/audit/rules.lua`) shared a pure decision across both callers and inspection (R3). | A query cannot receive before or after rules (R4). This preserves purity. Independent contributions must be composed at setup or consulted by the query. The game lacks a standard way to declare the allowed contributions, dependencies and conflict policy. |
| Restrictions and exceptions | [Amendments](../../src/catalog/compile.cpp#L40) see original and effective inputs. A final body guard can validate them. | Registration order can make protection disappear after redirection (A1). The contract needs explicit proposal, final validation, commitment and consequence stages. Some restrictions are absolute and some allow named exceptions. |
| Continuous behavior | Attack attributes (`games/quali/definitions/rules/actions/attacks.lua`) are computed from grants and frozen for later work. Prevention (`games/quali/definitions/rules/health/prevention.lua`) checks live state at impact. | Different capture times are meaningful. No declared dependency graph, suppression policy, conflict diagnostic or cycle policy connects independently authored calculations. Start with acyclic evaluation and explicit rejection of ambiguous cycles. |
| Consequences and invariants | Health (`games/quali/definitions/rules/health/actions.lua`) separates a shared HP change from Damage, Life Loss, payment and their resulting facts. | Calls and facts have no declared postcondition or publication obligation. A new path can silently omit or forge the fact consumers rely on. The correctness of a final value alone cannot decide this. |
| Timing and settlement | Turns (`games/quali/definitions/rules/clock/turns.lua`), round expiry (`games/quali/definitions/rules/actions/bindings.lua`) and outcome (`games/quali/definitions/rules/clock/outcome.lua`) are authored outside C++. | The game hand-orders windows, cleanup and outcome checks. It needs to say when eligibility freezes, what happens if the source leaves, who orders competing effects and when a decision becomes final. |
| Introspection | [C catalog inspection](../../src/api/catalog.cpp) lists callable signatures. Trusted history exposes rule evaluations. | A caller cannot discover the subject taxonomy, authorized entry paths, modifier sites, applicable rule set or deciding reasons from these signatures. Rejection normally rolls the draft back. Supply a detached decision explanation without publishing failed gameplay. |

### What a rule author should be able to publish

A rule package should be able to answer the following questions at setup. This is a proposed contract, distinct from the current API.

| Published information | Example for a movement rule |
| --- | --- |
| Identity, owner and domain | The movement rules own entry into a destination by a positioned Combatant. |
| Inputs and evaluation time | The mover, origin and proposed destination are known at declaration. The effective destination and blocking conditions are checked again at commitment. |
| Baseline and dependencies | Arrival reads effective blocking and the mover's permission to share. The dependency is on those decisions, independent of which Status contributes to them. |
| Allowed contributions | A Status can grant permission to share. It cannot erase the requirement for a valid destination. A suppression can disable one contribution while leaving another active. |
| Combination and conflict policy | Any unsuppressed sharing grant suffices. If several have finite charges, the game decides which to use. Ambiguous ordering requires a declared tie-break or an explicit choice. |
| Authority, result and evidence | Only the position owner commits the transition. The result identifies origin, destination, cause, applicable grants and disposition. The audience determines which reasons may be shown. |

A label on a guard does not by itself provide these semantics. Named contributions should be exposed only at boundaries the rule author intends to vary. Other calculations can stay private. This keeps an Ability that grants one exception from gaining general authority over the action.

The strongest existing pattern is the separation of HP mutation from named consequences. The largest risk is pretending that a named procedure by itself defines a protected game concept. Quali's foundations (`quali/docs/intent/foundations.md#game-vocabulary-rules-systems-and-engine-space`) and public gameplay calls (`quali/docs/intent/gameplay-calls.md`) describe the boundary worth preserving.

## 3. Ability definition

**Question.** How much can an independent designer express by referring to the published game concepts?

| Capability | What works | What remains |
| --- | --- | --- |
| Programs and type checking | [Lua authoring](../../lua/author.lua) lowers expressions into checked native programs. [C callers](../../tests/contract.c) use the same catalog. | The public language exposes low-level operations. A content author needs typed calls, named results, scoped authority and diagnostics that identify the offending declaration. Quali import (`games/quali/legacy_import/program.lua`) recognizes specific program shapes and cannot establish general authorability. |
| Definition, binding and occurrence | The duel (`games/quali/duel.lua`) shares printed models. Play (`games/quali/legacy_import/play.lua`) binds sources, pays and queues. | Printed membership, temporary grants, removals, copied effective membership and frozen uses need separate identities. A grant kind currently selects a preinstalled listener. It does not grant arbitrary new code or generic membership edits. |
| Targeting and choice | [Selection](../../lua/standard/collections.lua), declaration (`games/quali/legacy_import/play.lua`) and resolution (`games/quali/legacy_import/resolve.lua`) share candidate logic for some paths. | Define subject, anchor, chooser, visibility, minimum, maximum, distinctness, ordering, capture time and invalidation once. Multiple groups, optional choices, split quantities, simultaneous commitments and no-legal-answer recovery need common policies. |
| Reaction and lifetime | [Listeners](../../lua/standard/watch.lua) capture source and holder and spend before responding (A2). [History](../../lua/standard/history.lua) can distinguish publication from live reads (A4). | A reaction's eligibility, earned work, resulting effect and charges have separate lifetimes. Define each boundary, including loss of source, subject, controller or host. |
| Replacements and intervention | [Layers](../../lua/standard/modifiers.lua) compose ordered transformations. Pending procedures can be rewritten with compatible signatures. | Specify who orders competing replacements, whether a replacement may apply twice, how to revalidate and what counts as use (A1, A5). A copied invocation may need new targets and authority while preserving its cause. |
| Cost, obligation and recovery | [Payment reversal](../../../../examples/strata/exchange.lua) performs a compensating transfer for the latest payment. [Denial](../../tests/features/settlement/settlement.lua) can preserve an earlier cost. | A per-payer refunded flag cannot identify multiple outstanding receipts. Require exact allocation, partial settlement, reassignment, deadlines and one-time compensation as authored contracts. |
| Historical and higher-order behavior | [Repeat and property copy](../../tests/features/history/causes/causes.lua) work for declared signatures and fields. Live and frozen answers coexist (A3). | A named allowlist is useful. Designers also need to select eligible definition families, bindings, occurrences, pending items and specific rule contributions as values within allowed operations. Preserve immutable history. |

## Where the architecture should grow

**Keep one runtime and two levels of author authority.** A rule package declares the legal vocabulary, checked effects, decision policies, evidence and entry paths. An Ability package imports that vocabulary, composes calls and contributes to authorized decisions. Both compile through one catalog. A native caller must receive the same guarantees as a Lua caller when using the restricted content path.

- **Use authoring first** for concept inheritance, relation schemas, target specifications, decision composition, named results and ordinary status policies. Lower these to current queries and procedures where possible. Keep the prepared semantic descriptions available for inspection.
- **Use native enforcement** for guarantees that disappear after lowering, including write and publication permissions, durable evidence references, exact pending-instance addressing and safe settlement across pauses. Define the portable contract before choosing new opcodes.
- **Keep game decisions in the game**. Quali defines what occupies a Spot, which status grants an exception and whether to consume a charge. The engine validates the declared choices and preserves their outcomes.

Omni's named actions (`omni-engine/docs/named_actions.md`), typed relations (`omni-engine/docs/relations.md`) and behavior vocabulary (`omni-engine/docs/behaviors.md`) are useful prior design sketches. Their guarantees require independent tests in Strata. The [next experiments](design-tests.md) put the three pillars under the same pressure.
