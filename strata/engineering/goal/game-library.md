# Complete game concepts

This goal applies [Chapter III](engine-design.md#iii-expressive-completeness-and-composability) to the game standard library. It follows the [existing family order](README.md#implementation-order). Quali supplies the release requirements. Other games help identify what follows from a concept and where games legitimately differ.

> Once the author has named a concept and supplied its rules, what work can Strata reliably perform on their behalf?

An author should be able to read the rulebook and find the decisions that distinguish the game. Declaring a zone should settle how to read and maintain its membership. Choosing an order should settle how to preserve the untouched part during a reorder. Neither decision determines who can look, who may act or what an empty pile means.

## Where assumptions belong

* **Foundation** owns identity, atomic changes, execution, suspension, history, authorized observation and replay. Use existing execution paths first.
* **Game standard library** owns consequences of an explicit declaration. A compatible operation takes the declaration itself. Derive its checks, inputs, results, evidence and inspection from that declaration. Reject incompatible shapes at authoring time when knowable. Keep dynamic checks with the operation.
* **Prefabs** are optional working compositions of named rules. Choosing one opts into documented conventions. Show those choices in inspection and allow a game to replace one policy with an ordinary rule or script while keeping the other guarantees. A prefab should expand into the same operations a custom rulebook would use.
* **Game** owns vocabulary, disclosure, timing decisions, exceptions, outcomes and content. Keep public authority explicit. A declaration grants no new player access by itself.

Prefer an existing owner over another wrapper. An operation earns a place when it removes a decision the author would otherwise have to repeat or protects an invariant across multiple steps. Avoid a second scheduler, membership index, random stream or history for the convenience of a prefab.

## What to prove

| Declaration | Consequences to offer together | Decisions a game or prefab can supply |
| --- | --- | --- |
| Ordered membership | One identity for reads, admission, transfer, position, permutation, sampling and shuffle. Preserve unaffected order and exclusion claims. | Deck direction, visibility, shortage, deal order, destinations and reshuffle timing. |
| Presence and lifetime | Distinguish creation, entry, departure, return and retirement. Identify the visit whose cleanup is due. | Whether a piece survives departure, what resets, where it returns and which attachments follow. |
| Beat | Identify one visit to a named interval. Expose entry, current authority, outstanding decisions, completion and resumption through existing time and match contracts. | Turn sequence, eligible participants, skips, repeated phases and renewal boundaries. |
| Pending work and priority | Refer to exact work and named inputs. Share inspection, pass invalidation, response windows, resolution and continuation. | A stack may resolve newest first and reopen after one item. A queue may drain oldest first without responses. Keep work order and priority independently selectable. |
| Selection, targets and copies | Derive eligible choices, count, chooser, ordered results and binding scope. Retain origin and separate each copy's answers. | Random or deliberate choice, when to recheck, retargeting rights and handling of lost subjects. |
| Quantities, costs and allowances | Share bounds, requested and applied changes, affordability, receipts and scoped usage. | Which outcomes count as payment, how to compensate, renewal turns and overflow. |
| Relations and space | Reuse inverse membership, attachment and release, occupancy, neighborhoods and traversal. | Inheritance, blockers, permitted destinations and movement costs. |
| Settlement and outcomes | Preserve the cause of earned work, settle mandatory consequences and expose an explicit boundary for outcome checks. | Elimination, ties, victory and which pending effects survive. |

These are design obligations to test against real rules. A single ordered list should be useful without turns, priority or a deck. A forced sequence should run without fabricating player decisions.

## First acceptance cases

1. **Ordered zones.** Declare two owned zones once. Transfer using their handles, reject a full destination without mutation and identify both sides of a successful change. Reorder a chosen prefix while preserving hidden members. Exercise a non-card inventory and Quali's Timeline. Keep a field edit distinct from a transfer that publishes departure and arrival.
2. **Visits.** Let a piece leave and return during its own cleanup. Old cleanup cannot remove the new presence. Compare a persistent piece and a temporary token. Try the same lifetime boundaries with an allowance that renews on a new visit.
3. **Beats and work.** Suspend a response for a private choice, restore it, change eligibility and resume the correct interval exactly once. An empty pending list alone cannot end an interval with an outstanding decision. Run an automatic queue with the same work operations. Extract a stack prefab only once its policy choices can be stated independently.

## Lifetime and time boundaries

Treat an identity and each interval in which it participates as separate things. An opening event can distinguish two visits by the same piece, two turns for the same player or two trips through the same phase. Reuse the appropriate opening for allowances, pending choices and pass agreement. Preserve the original evidence when a later interval begins.

* A presence may open on creation or on an existing identity. Its departure may need to change membership as part of a batch, publish the whole group and only then release dependent state. Finishing one departure twice, or after a subsequent departure, must leave the later visit alone. The game specifies resets, retirement and the facts that constitute departure.
* A beat may be a single stage or an enclosing scope. A player decision, the presence of queued work, a response window and a suspended resolution are distinct conditions. Inspection and advancement must agree during each. Reuse the clock and match boundaries for timing. An unchanged label cannot validate an old pass.
* Pending work retains its own identity and declared argument names through edits, removal for resolution and suspension. The host can recover those values without guessing argument positions. Trusted inspection leaves disclosure to the game. A stack convention should select work order and response behavior without owning another list.

## Quantities and spending

Distinguish a stored quantity, the part available for expenditure and the authority to spend it. A loss may stop at a floor. A payment that promises an exact amount must prove that amount was applied. A game can give a different meaning to fulfillment through an explicit operation. Preserve the cause, original request, effective change and actual result across intervention.

1. **Adjust a quantity.** Preview a bounded gain and an excessive loss without mutation. Use the same calculation for a single action and simultaneous writes. Report the actual change even when zero. Quali distinguishes Damage, Life Loss, Heal, Life Gain and payment despite their common HP storage.
2. **Spend a resource.** Two charges against the same account share capacity even if they have different names. Separate suppliers retain independent capacity. Use the existing payment machinery for adjustments, reservations, commitment and evidence. An intervention that prevents exact expenditure cannot leave an earlier debit committed.
3. **Use an allowance.** Count uses per subject in one visit. An inactive interval grants nothing. A new visit renews capacity without validating a stale choice. Preserve a separate reservation when a decision must hold a right before committing it. A game can instead designate explicit renewal points when the counter itself is visible between stages.
4. **Compose the rules.** Charge an allowance alongside a stored resource. Compare inspection with execution across a failed payment, a private choice, renewal and replay. In Quali, preserve movement correction, the independent Step and Turn limits and the rule that exhausting either can bypass Main.

## Relationships, inheritance and space

Distinguish a predicate about two subjects, a stored set of links and a dependent that borrows state from one host. Use the existing source of truth for each direction of a relationship. A physical location also requires membership. Neither matching coordinates nor a borrowed origin grants a piece a place on the board.

1. **Read both directions.** A reference-backed relation can derive the matching subjects through its index while respecting both endpoint concepts. Preserve arbitrary predicates and separately stored many-to-many membership. A relationship declaration should supply the operations to inspect and edit its links without reconstructing program names.
2. **Keep attachments coherent.** When a designated container supplies order, derive its reads and placement writes from that decision. Attach, move and detach must preserve unrelated order, capacity and the exact previous host. A delayed release cannot detach a later binding of the same item. Let the game designate requirements, departure destinations and extra facts.
3. **Inherit deliberately.** An explicit host field change should carry declared values to dependents before observers can act. A dependent may keep independent ownership, recover its own value on release and use its host as an origin without becoming a board occupant. Read the origin at the appropriate event after a transfer or departure. Distinguish this live relationship from copying a value at creation.
4. **Locate and move.** Derive co-location, distance, adjacency, neighborhoods and range from the declared grid and valid endpoints. Distinguish occupants from blockers and geometric candidates from permitted destinations. Reuse the movement action for admission and execution. Preserve placement, exchange, Quali's chosen ordering and authored patterns as independent choices.
5. **Traverse a board.** Distinguish distance from reachable cells. A uniform step budget should respect the board's adjacency, visit each reachable cell once and terminate on cycles. A game can replace the default clearance rule with a directed crossing predicate. Keep projection independent of spending and movement.

## Conditions, observation, settlement and termination

A condition answers a question at a particular time. An observation can earn work at that time. Treatment can change the answer, including while input is suspended. A decision to end play belongs at a boundary the game designates. Preserve these distinctions while deriving the repeated checks, evidence and cleanup from their declarations.

1. **State and change.** Declare a subject-local predicate once. Use it for current and historical tests, ordered filtering and observing entry or exit from a state. A repeated observation with no change earns nothing. Distinguish explicit field reads from dependencies on other subjects or computed rules.
2. **Capture and deliver.** A listener can capture the cause and prior state before treatment, survive a private decision and deliver or lapse under the existing timing policy. Reuse the settlement declaration for deferral and inspection. A change of controller or retirement must not rewrite what was observed.
3. **Reach stability.** Direct treatment and simultaneous changes share one mandatory boundary. Preserve the requested first group and include dependencies changed by the initial writes in subsequent waves. Reject an unbounded cycle without partial effects. Keep nested admission and treatment receipts attributable to their own causes.
4. **Determine an outcome.** Evaluate one roster at one declared checkpoint. Separate ongoing play, a unique winner and a result requiring adjudication. A game can choose survival, a score threshold or another predicate. Preserve the participants and qualifying group even after cleanup. In Quali, check the chosen Champion independently of Timeline exhaustion and finish both opening Draws before judging the latter.
5. **End once.** Use the declared match clock, command guards and disposition of pending work. Account for work generated during cleanup. Never reopen a completed match through a repeated check or give an unresolved tie an invented winner. Keep game-specific disposition and public event names configurable.

## Selection, random sampling, ordering and distribution

Choosing members, deciding their order and assigning them to recipients are separate decisions. Share the candidate definition, authority, result and evidence wherever possible. A sampled member is still in its source until a game operation moves it.

1. **Select from one pool.** Derive a single choice, an exact number or a bounded group from the same declaration. Preserve the distinction between answer order and source order. Validate the complete selection after interruption, without exposing a partial result or granting another actor the decision.
2. **Order what was shown.** A permutation commits exactly the offered identities. A changing live selector may gain candidates. A reveal must never silently replace a missing item with an unseen one. Keep the unrevealed suffix out of private prompts and retain the game's control over disclosure.
3. **Sample without moving.** Use the session stream to sample distinct identities without replacement. Reject impossible counts before drawing, consume no randomness for a forced result and distinguish a sample from shuffling the underlying collection. A probe, rejected input or restored decision must not cause a reroll.
4. **Distribute once.** Bind a distinct ordered supply and an ordered roster before delivering anything. Reuse ordinary operations for each assignment. Support alternating and consecutive shares, reject a short supply or invalid recipient, and preserve who received which item in which distribution. Test an interrupted or denied transfer without partial delivery.
5. **Keep policy local.** A deal can choose conventional routing over declared zones. Quali owns its reveal facts, destination count, Discard intervention and separate Timelines. Test a non-card allocation and a second consumer of the same selection in a different order.

## Horizontal composition

Read the game across families. A declaration should remain useful when the next operation belongs to a different family. Look for repeated names, recovered storage fields, hand-built projections and duplicate installation. Distinguish a required policy decision from knowledge of how a declaration happened to compile.

1. **One roster, several rights.** Let a roster supply eligibility to priority, stable membership to distribution and victory, and explicit succession and rotation to the game. An absent responder can remain an owner and a contender. Preserve an explicit alternative list.
2. **One visit, several consumers.** Use the same clock for stage checks, continuation previews, spending windows, response lifetimes and match progression. Resolve the effective destination of the chosen branch, including a deferred return. A prediction grants no command authority.
3. **Assemble a match once.** A named stack or queue carries its operations, holds and inspection into the match. Include commands before applying match gates. Respect an existing installation of the same declaration and reject conflicting owners. Keep the strict composition checks for independent definitions.
4. **Follow an adjustment across boundaries.** Use the same quantity for changes, conditions, historical reads, settlement dependencies and scoring. Derive what a published change identifies. Let the game choose whether to decide immediately or after mandatory consequences and how to handle silent writes.
5. **Play the combination.** Exercise an independent small game from setup through a private choice, intervention, resolution, settlement and completion. Follow the evidence across families. Check a changed policy, stale authority, restoration and replay. Remove corresponding plumbing in Quali while retaining its actual timing and information rules.

## Action declaration integrity

Follow the same declared Action from a rule fragment into a complete game. A builder may produce several helpers and an operation. Only the operation inherits its declaration's authority. Give publication, input mapping and catalog indexing one way to recognize it.

1. **Admit before intervening.** A game can require live participants at the point where it publishes its vocabulary. Preserve the original checks, projection, rejection reason and order of interventions. A second intervention must run after the first and before spending or mutation.
2. **Publish deliberately.** Keep isolated rules usable without the complete game. Preserve private helpers, action and chain scopes, and distinct commands. An unrelated definition with the same spelling cannot acquire an intervention.
3. **Verify both directions.** Inspect a public signature and follow an executed receipt to the same declaration. Compare shared behavior across loaders, including a refused operation, a committed veto and replay. Keep the affected inputs, shared veto families and timing decisions in game policy.
4. **Keep restrictions through assembly.** An explicit refusal to export at either the declaration or the use site wins over a default. Distinguish omitted publication from an explicit refusal. Withhold both the operation and its eligibility query from restricted content until their declared admission requirements have been bound. Preserve trusted use of isolated private fragments.
5. **Keep identity through lowering.** A typed call to a named Action must still identify its installed declaration when lowering to native names. Exercise independently built namesakes, string calls, generated helpers and a prefab with an Action handle. A catalog and a directly opened game must agree.

## Composed admission and generated operations

When one declaration uses part of another, identify exactly which checks, charges and effects belong to the combined action. Prove shared admission with a finite grant. A preview must allocate it once, rejection must leave it intact and success must record its use under the action that committed. Preserve separate transfer rules where the source releases its claim in the same batch.

Expose the operations, decisions, signals and input contracts that a declaration already produces. Exercise them through another family without guessing generated names or repeating a signature. Check nominal identity through setup, evidence, suspension and replay. Keep private helpers private.

## Test adequacy under composition

Hold feature expansion while checking whether the suite detects broken guarantees. Assess each scenario against an expectation independent of the generated operation. Separate decision, mutation and evidence. Check invalid attempts, changed authority, a late failure, suspension or restoration where meaningful. A correct final state can still have a false receipt.

1. Exercise representative historical defects and plausible neighboring faults in isolation. Require a green control and an identified failing assertion. A missing mutation site, compilation error, timeout or unrelated failure gives no credit.
2. Track the exact combinations exercised. Distinguish a selected witness from a suite-wide measurement. Keep untested intersections open and report survivors.
3. Compare generated play with small independent models. Retain reproducible seeds, simplify failures and check that adverse paths actually ran. Keep replay, isolation and causal evidence independently observable.
4. Put the resulting contracts on the normal headless test path. Keep mutation work in test tooling, with no production switches or secondary gameplay authority.

For counted choices, compare feasibility and every offered continuation with complete legal assignments, including exhausted and overlapping pools. For shared payments, group claims by the balance they spend and check the tightest applicable limit independently of operation and supplier. For equal shares, vary roster size and quota independently. Check the schedule used for admission, effects and receipts against the same external expectation. Test failure on the final delivery as well as the first.

For mandatory consequences, predict the ordered treatments and their causes before reading engine output. Vary the order of competing decision rules, preserve the winning checkpoint through cleanup and account for each pending entry at completion. Exercise a cycle that genuinely cannot settle and a terminating chain at the same budget. Recheck authority and identity across suspended work, renewal and replacement. Compare spatial results with explicit coordinates independently of both projection APIs.

Measure execution separately from fault detection. Count the native library, its public entry points and the Lua authoring and host code on clean runs. Inventory unloaded modules and uncalled functions. Use misses to choose tests with observable outcomes. Verify authority and evidence at the native interface even if a higher-level wrapper normally filters the result.

Measure both outcomes of each source decision independently of function entry. Include Lua short circuits, loop termination and decisions on the same line. Demonstrate that instrumentation preserves values, evaluation order and early exits. Use uncovered paths to challenge composed behavior with independent expectations. Distinguish unreachable guards, unchecked combinations and observed defects. A passing execution count alone cannot establish correctness.

## Completion test

For each case, record the smallest existing composition and classify its friction. Show a short public declaration, a policy variation and an independent use. Remove the superseded wiring in the standalone Quali rulebook when equivalent. Preserve public names and evidence or explain any compatibility change. Keep the original game as a reference.

Check authoring, interaction, query, evidence and intervention together. Probe and execute the same constraints. Exercise denial, interruption, stale input, restricted views, save and restore, and deterministic replay where applicable. Account for exclusions and unresolved combinations using the [composition checks](../audit/design-tests.md#composition-checks-for-every-family). Record results in [progress](../progress.md).

Judge progress by which obligations disappear from the game and which legitimate variations remain expressible. Track engine changes, coverage and performance separately.
