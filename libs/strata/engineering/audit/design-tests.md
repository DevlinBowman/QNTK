# What the next implementation must prove

> Historical references to external game files and commands use the original sandbox layout.

[Audit](index.md) · [Current observations](evidence.md)

## Implementation progress

- [Event reconstruction](../../tests/features/history/corrections/occurrences.lua) covers the first priority, including same-kind replacement, ordinary integer arguments, deletion and common-prefix evidence.
- [Movement](../../tests/features/authoring/actions/rulebook.lua) and the [direct C contract](../../tests/contract.c) exercise protected calls, live roles, effective input checks and exact receipts. The [independent permission](../../tests/features/intervention/permissions/passage.lua) checks one friendly blocker, competing waivers, multiple charge claims, use and expiry. These tests use a small standalone rulebook.
- [Action and chain identity](../progress.md#one-chain-several-meanings) now survives nested reactions and suspended execution. [Publication tests](../../tests/features/history/projection/publication.lua) cover visibility before reactions, 64 ordered members, rollback, interruption, save and replay. Atomic publication covers the selected facts. Cross-input settlement still requires a separate policy.
- [Exact work](../../tests/features/queue/control/addressed.lua), [choice recovery and delayed costs](../../tests/features/payment/settlement/commitment.lua), [redirect and permission arbitration](../../tests/features/intervention/permissions/arbitration.lua) and restricted printed effects (`tests/features/corpus.lua`) now cover those individual paths. The [first combined test](../../tests/features/payment/accounts/allocation.lua) now covers mixed credits, partial payment, reassignment, compensation and copying. Broader timing and eligibility combinations, audience-safe explanations and a second independent game remain open.

## Acceptance criteria

The remaining scenarios are proposals. Examples of new rules here are hypothetical. Keep the game definition fixed during each independent Ability extension. If an extension requires opening the original rule body, record exactly what the contract failed to expose.

### Composition checks for every family

Apply [Chapter III](../goal/engine-design.md#iii-expressive-completeness-and-composability) to all five families. Start from an isolated test and a game-independent example. Verify the Quali path separately. After the contract exists, hold it fixed and try an independently authored combination. Track [executable evidence](../progress.md#composition-evidence) separately. Each challenge stays open for untested distinctions and outstanding game integrations.

| Family | Independent challenge | Evidence to inspect |
| --- | --- | --- |
| Ability lifecycle and timing | Shift control after capture, then retire the source before admission. | Original authority and cause, live decision rights, explicit survival or invalidation. |
| Priority and resolution | Edit a buried copy while its parent awaits a choice. | Exact work, chooser, valid passes, resumption order and a bounded outcome. |
| Payment and commitment | Use the same operation as an effect and a cost. Intervene in each application. | Operation identity, payer, affected obligation, explicit policy on fulfillment and compensation. |
| Intervention and modification | Append a fragment that reuses a local result name. Prevent only one result, copy, retarget and suspend. | Each branch reads its own result. The original and copy retain independent inputs and linked evidence. |
| Settlement and treatment | Remove a listener in the group that earned its reaction. Let admission cause further mandatory work. | Capture before removal, declared treatment boundary, survival policy, stabilization before priority. |

Probe without mutation and verify rejection reasons. Compare execution, causal history, authorized disclosure, restoration and replay. Exercise a competing or cyclic path. Explain exclusions by type, authority, information, timing, lifetime or game policy. A missing pairing remains open until demonstrated or explicitly excluded.

For each batch record the scenario set and total attempted, then classify each by the deepest change required (content, rulebook, authoring library, mechanics, kernel or unresolved). Link tests and any reference differences. For each engine change record the failed existing composition, owner, independent use, superseded paths and impact on saves and suspended work. Count unexplained gaps and Card-specific engine handlers explicitly. Keep these counts separate from performance measurements.

### Check each tool at each layer

Start with a difficult card whose expected behavior can be stated independently of its wording. Keep the same scenario and change one assumption at a time. Record the first layer where the behavior becomes impossible or disproportionately hard to author.

| Layer | What to prove | Example for “this way” |
| --- | --- | --- |
| Runtime | A small game can express the distinction with public operations and keep it through a pause, restore and replay. | Two hits on the same subject have distinct completions. A nested hit has its own action. |
| Game definitions | The game gives each event its meaning and controls what an author may observe. | Requested damage, calculated damage and HP actually lost can all differ. |
| Discovery | Change one executable definition. Independent consumers should follow it without a second mapping. | Switch the helper from Delivered to Returned. [Preview and installation](../../tests/features/outcomes/discovery/consequences.lua) both reject the old selection. |
| Ability authoring | An expansion combines public operations without private reads, a new keyword or a new engine case. | Compare two losses, offer the difference, or sum a batch (`tests/support/prose/consequences.lua`). Verify that referencing a saved result never repeats an operation. |
| Language and editing | The tool can explain a binding, reject competing interpretations and produce an editable declaration. | Name the step, subject, field and zero policy. Compare a fresh sentence with an independently written ability in the same matches. |

**Reference case.** Forge at `9d1e21ce` connects damage and life gain in `forge-gui/res/cardsfolder/b/brightflame.txt` through a subability and a turn damage expression. XMage at `51fb7aa9` sums individual damage returns in `Mage.Sets/src/mage/cards/b/Brightflame.java`. Both suggest a useful regression case. Put an unrelated hit earlier in the turn and prevent one contribution in a group. Check the intended total for this invocation. A game must decide whether the relevant value is damage dealt, HP lost or something else.

**Exercised challenge.** “For each unit that actually lost HP this way, its controller may draw one card.” A scalar total loses identity and multiplicity. An attempt to append an occurrence to an entity list failed native type checking. The existing event iterator could stream individual facts, but had no collection result to retain for later use. The [outcomes projection](../../src/runtime/events.cpp) uses the existing event-list type, completion, ownership and bounded occurrence index. [Shipping](../../tests/features/outcomes/discovery/outcomes.lua) tests repeated identities and nested actions. Quali (`tests/support/prose/outcomes.lua`) tests owners and controllers that disagree, two units with one controller, departures, prevention and resumption between decisions. The scripted and prose versions use the same public calls.

**Two-action challenge.** [Participation across two actions](../../tests/features/outcomes/grouping/contract_result_join.lua) offers one choice per surviving subject affected by both and sums repeated contributions. A unit returns under a new controller. Grouping by subject includes the returning unit, while grouping by visit excludes it. [Scoped measurement](../../tests/features/outcomes/discovery/contract_scoped_history.lua) checks earlier and nested hits, prevention and a pre-hit cap. The [indexed comparison](ownership.md#grouped-results-before-and-after-indexing) covers increasing group size. Next, revoke eligibility while the first answer is pending.

## 1. Define Move once, then give it unfamiliar callers

The test of the rulebook is whether the author can start with only board geometry, state and baseline rules, run an ordinary turn, and then admit a separately authored expansion. No Ability definitions are necessary for the first game to function.

### Trace the shared responsibilities

| Owner | Declares | Adaptation test |
| --- | --- | --- |
| State | Stable entities, positions, presence, facing, properties and who may write them | Two entities can share a position when the game permits it. A position change need not be a Move. |
| Game concepts | Permanent, Combatant, Spot, subject requirements, valid transitions | Introduce a new immobile Permanent. It can occupy a Spot without becoming a legal mover. |
| Derived decisions | Occupants, blocking, effective statuses, permission to share, navigation restrictions | Grounded suppresses the contribution of Flight. Another independent permission can still apply. |
| Action | Move's request, origin snapshot, applicable checks, displacement, result and consequences | One final validation sees the effective destination after interception. A successful Move emits one semantic completion. |
| Entry policies | Source authority, phase, costs, budgets and choices | Phase movement spends a component on success. Ability movement uses the same destination policy without that phase charge. |
| Ability | Select a mover and destination, request Move, react to its result or contribute an allowed exception | The Ability cannot write position directly, mint a Move completion, silently change the payer or bypass unrelated restrictions. |
| Host | Ask for legal candidates, preview the next observable outcome, explain an allowed or rejected decision | Reuse the decision behind execution. A pending choice remains visibly conditional. Explanations respect the viewer's information. |

Trace the current duel Move, Switch and Attach (`games/quali/definitions/rules/arena/layout.lua`), phase wrapper (`games/quali/definitions/rules/clock/phases.lua`) and Place (`games/quali/definitions/rules/permanents/lifecycle.lua`). They all manipulate related state. The baseline Move computes occupancy by counting Arena entities at the proposed offset. Switch exchanges coordinates in a batch and conditionally emits two LeaveSpot facts. Place establishes Arena membership and facing. Move currently emits no LeaveSpot fact. These facts describe the trial. The game should explicitly designate which transitions require each consequence.

Share the authority to commit positions and capture before/after values. Preserve the different entry conditions, use of budgets, treatment of occupants and semantic occurrences. In particular, implementing Switch as two Moves would expose an intermediate state, conflate permission policies and trigger the wrong reactions. The same concern applies to teleportation, placement and restoration.

The existing Quali implementation provides useful discriminating cases. Destination policy (`quali/src/effect_lib/actions/move/orchestration/execution/destinations.lua`) separates occupancy from a mover's permission to enter. Effective occupancy (`quali/src/orchestration/queries/effective_occupied.lua`) separates presence from blocking. Status definitions (`quali/src/rules/statuses/catalog.lua`) give Tiny three independent effects and Grounded selective suppression. Phase allowances (`quali/docs/intent/state-and-identity.md#move-phase-navigation-allowances`) distinguish causes. These are evidence for the abstraction. They do not belong in the native vocabulary.

### Require one decision to serve every consumer

1. Given the same state, context and proposal, compare destination enumeration, an individual legality read, fork preview, submission and the returned result. Track the first place they disagree. A rejected action spends no movement component.
2. Add Flight after baseline compilation through an admitted grant. Suppress and restore it. Then add Tiny independently to the mover and to an occupant. Verify blocking, entry permission and targetability separately. A waiver of occupancy must leave geometry, subject, timing and departure rules intact.
3. Add a previously unseen permission, **the next successful Move into a Spot occupied by exactly one friendly unit**. Install it as an independent contribution, with no changes to Move, Flight or callers. It expires at the next turn boundary. Empty movement, a competing waiver and a rejected move must follow explicit consumption policies.
4. Add a redirect after choice. Change the destination to one blocked by a different rule. The game must declare original-only and final checks separately. Reverse package registration order. Results must agree when precedence is explicit, or admission must report ambiguity. Do the same with two opposing redirects and a cycle.
5. Interrupt between choice and commit. Remove the granter, change the mover's controller or invalidate every destination. Each path must terminate, reoffer, or await a specifically named future event under declared policy. Restore from each wait and repeat with the original and a different allowed answer.
6. Ask why the Move succeeded after the permission is gone. The trusted account must identify request, effective destination, rule and contribution identities, source, applicable time, suppression, selected exception, consumed charge, committed transition and resulting facts. A player may receive a redacted answer. Rejected previews must leave live history unchanged.

R3 proves a small truth table in a separate fixture. Steps 2–6 require independent extension, lifecycle and explanation beyond that fixture.

## 2. Make Enemy a typed relationship

Start from the designer's phrase “target an Enemy Permanent.” The noun supplies the domain and inherited expectations. The Role qualifies that domain relative to a trusted origin. The selection specifies who chooses, when it is captured and when it is checked again.

| Question | Quali's source of truth | Stress case |
| --- | --- | --- |
| Enemy Arena Permanent? | Current control relative to the origin controller | Change control while leaving ownership unchanged. Remove Arena presence without retiring the physical Card. |
| Enemy Card in a Zone? | Stable ownership plus the explicit Zone | Reject a bare Enemy Spell without a Zone. A hidden match in an internal query may be unavailable to the chooser. |
| Enemy Skill? | Current controller of the attached host | Move the Skill to another host, then remove the host. |
| Enemy pending Ability? | Frozen occurrence controller for this role query | Change control of its original source after declaration. Distinguish that change from an explicit transfer of pending work. |

See Quali's selection contract (`quali/docs/intent/gameplay-calls.md#declared-intent`), noun and Role applicability (`quali/src/game/concepts/selection.lua#L130`) and role evaluation (`quali/src/game/roles/selection_qualifiers.lua`). The Combatant relationship helper (`quali/src/game/roles/permanent_relationships.lua`) has a narrower domain. Extending it indiscriminately to every noun would change existing meanings.

**Acceptance test.** An expansion adds a new subtype and a temporary control exception. Every eligible selector inherits them from the declared concept and relation. Old effects that froze a relationship keep their answer. Live queries reflect the change. A wrong subject kind fails admission when statically known, otherwise at the operation boundary. Ask which ownership or control fact decided the result. A3 currently proves just the live/frozen distinction for one simplified Permanent predicate.

## 3. Combine the three pillars in a new Ability

> The first time this round an opponent spends energy earned from an Ability you controlled last round, you may move the unpaid portion of that cost to a friendly Permanent. If it leaves before settlement, release its obligation, compensate the original payer for the amount already taken, and copy the Ability that earned the energy.

This is deliberately underspecified as a Card. Use it to discover which decisions belong to the game. For the first fixture define a single eligible earning Ability, oldest eligible units first, one outstanding cost, a partial debit, and a copy that freezes the original definition but requires fresh targets. Then vary each choice independently.

| Boundary | Game must specify | Runtime must preserve |
| --- | --- | --- |
| Earning and spending | Allocations across mixed gains, controller at earning, round boundaries | Identified earning occurrence, transferred amounts and allocation receipts. A scalar delta cannot establish ownership of fungible units. |
| First eligible use | Match, reservation, cancellation, consumption and tie-breaking | One reservation across nested responses, waiting and restore. Competing effects cannot both spend it. |
| Reassignment | Eligible obligor, consent and the exact unsettled amount | Independently addressable obligation, prior payer, new obligor, committed debits and remaining quantity. |
| Departure | Loss of presence versus retirement, ordering against final payment | Exactly one terminal outcome. Compensation references a specific debit and cannot be repeated. No unrelated accepted input disappears. |
| Copy | Which definition and changes survive, authority, costs and retargeting | Fresh occurrence, link to the earning occurrence, source history, independent choices and no duplicate physical Card. |

Run opposing branches. Settle before departure and depart before settlement. Copy twice and retarget only the first copy while another item is above it. Omit an unrelated earlier command. Make a payment transfer before a second reaction tries to consume the same entitlement. Assert conservation, identity, causal explanation, bounded progress, player-visible information and replay on every branch.

## Recommended sequence

1. **Protect evidence during reconstruction.** Add a distinct occurrence reference contract across authoring, input validation, stored values and replay. Begin with I1. Test same-kind replacement, deleted occurrences, ordinary integer arguments, valid prefix references and omitted-input replay. Prove the old referent is retained or the rebuild fails without changes.
2. **Publish one protected game action and one typed relation.** Build the baseline Move and Enemy examples above with a small rule authoring surface. Compile roles, decisions, legal entry paths and consequence contracts once. Check writes and publications at catalog admission, including indirect calls. Keep trusted baseline authoring available. Use both Lua and a direct C caller to verify parity.
3. **Define how an action survives time.** Address work by exact instance and bind live, frozen or historical inputs explicitly. Give each wait a recovery path. Require settlement policies for eligibility loss, source departure, choices and intermediate commitments. Verify I2, I3 and A3 through restoration.
4. **Open the rulebook to independent contributions.** Implement typed decisions, selective exemptions, precedence, final validation, suppression and use accounting. Verify R4, R5, A1, A2, A4 and A5. Preserve pure queries and avoid introducing another evaluator. Test privileged explanations and audience-specific projections throughout, including I4.
5. **Try to break the design.** Run the unknown permission and deferred-cost scenario with separately authored packages. Repeat in a second game with a different occupancy rule and Role policy. Expand the matrix across ordering, repetition, capture, visibility, rollback and long histories. Record every change required to a previously published concept or native mechanism and why.

The decision criterion is the smallest owner that can enforce the missing guarantee. A new game policy belongs in the game. A reusable declaration belongs in the authoring layer if it lowers without losing meaning. A change belongs in the runtime when existing programs cannot guarantee identity, authority, atomicity, progress or evidence. Revisit these boundaries when a counterexample requires it.
