# Can a rule ask which enemies attacked this turn?

20 December 2026 · Standalone Strata, working tree based on `16390f4`. [World and History goal](../../goal/world-and-history.md) · [Rulebook](world.lua) · [Existing filter API](../../../docs/standard.md#filters-and-history)

**A rule can now use [`Std.Filter(Enemy)`](../../../docs/standard.md#find-things-by-concept) whether Enemy is a concept, a relationship or a named selection.** The [direct filter test](../../../tests/features/selection/contract_world_filter.lua) starts with a concept. The rulebook below starts with an ordered selection. Both use the same public lookup. A separate question remains about which relationships should be evaluated at the time of an attack.

## What Quali makes easy

In the local `qualiod-redux/quali` checkout, the useful behavior sits above the small ordered matcher in `src/engine/queries/filter.lua`.

- `src/schema/game/entity_types.lua` declares Combatant under Permanent. `src/game/things/concepts.lua` exposes ancestry independently of the representation carrying a value.
- `src/game/concepts/selection.lua` supplies the population and relationship for a noun. `src/game/roles/selection_qualifiers.lua` follows controller for a permanent, owner for a card and host controller for a skill. The author can reuse Enemy across these contexts.
- `src/game/roles/permanent_relationships.lua` restricts its combat relationship to two combatants. The selection vocabulary also permits Enemy on other permanents. Preserve both meanings when a game needs them.
- `src/orchestration/queries/abilities/past_membership.lua` turns an earlier collection of identities into an inclusion or exclusion test on candidates. Finding candidates and deciding whether a specific action can target them remain separate questions.

The transferable idea is that the definition supplies the route to its instances. Each game chooses its nouns, relationships and default perspective. Structure below is a hypothetical subtype used to test the broader meaning.

## 1. What can be inferred?

In this example the game declares three players, a controller field and two Permanent models. Instances 4, 6 and 7 share one fighter model. Only 5 is a tower. Player 2 controls 4 and 5, player 3 controls 6, and player 1 controls 7. No instance stores Enemy, Opponent or a list of ancestors.

The [rulebook](world.lua) uses the following declarations with the default restriction.

```lua
local opponents = filter("Opponents", players, {relation = opponent})
local opposing = filter("OpposingPermanents", opponents, {via = controls})
local enemy = filter("Enemy", opposing, {concept = combatant})
local structures = filter("EnemyStructures", opposing, {concept = structure})
```

| Question from player 1 | Instance IDs | Reason |
| --- | --- | --- |
| Which permanents do opponents control? | 4, 5, 6 | Follow the indexed Controls relation from each opponent. |
| Which are enemies under the combatant definition? | 4, 6 | Combatant extends Permanent. Adding Permanent again produces the same IDs. |
| Which opposing structures exist? | 5 | Refine the broad population. Refining the narrower Enemy cannot broaden it. |
| Which enemies belong to opponent 2 or 3 respectively? | 4 or 6 | Intersect Enemy with that player's Controls relation. Selecting self yields none. |
| What if player 2 asks instead? | 7, 6 | The same selector follows opponents in roster order, then their members. |

**What survives inspection.** The [predicate compiler](../../../lua/standard/rulebook.lua) enforces the parent and relation endpoints. The [catalog](../../../lua/standard/symbols.lua) preserves the Enemy selector's concept, its source and Combatant's parent. The `via` link points to the generated members query. Controls links to that query and the query identifies the controller field. The test follows those links after restore and replay. A ThingInstance links to its model separately from its mutable state. [Thing properties](../../../lua/standard/authoring/properties.lua) place integers in live fields and text and Action references in setup records. An inspectable property does not necessarily have an in-rule field reader.

**Before direct filtering.** These attempts motivated the new public lookup. The first two sources now work directly with both `Std.Filter` and `Std.SelectionFilter`. The host can use `session:filter(player, enemy)` for the last case.

| Attempt | Observed result |
| --- | --- |
| Use Combatant directly as the source of `SelectionFilter` | Rejected with `expected an ordered query, projection or filter`. A unary test lacks an enumeration route. |
| Use the predicate-only Opponent relation as that source | Rejected with `relationship has no indexed members`. It works as a constraint on Players. |
| Use `rules:query("All", "", "list", a.entities())` as the source | Rejected with `missing filter result type`. The return shape says list and omits the element concept. Using a declared concept as the source removes the need for this query. |
| Pass the declared Enemy selector directly to `session:query_items` | `unknown definition Enemy`. The host needs `enemy.items` and two ordered context arguments. In a rule, `enemy(viewer)` supplies both. |

### Where the meaning of a restriction survives

The [declaration check](run.lua) changes only the restriction on Enemy. The population, controller relationship and perspective stay fixed.

| Restriction on opposing permanents | IDs | Result type in the compiled catalog | What the selector says about Combatant |
| --- | --- | --- | --- |
| Require Combatant through the concept field | 4, 6 | Combatant | Names the required concept |
| Return the Combatant test from a predicate | 4, 6 | Permanent | An additional predicate exists |
| Negate that same test | 5 | Permanent | An additional predicate exists |

The last two generated list queries expose identical sequences of call dependencies. Their executable tests give opposite answers. The [selector description](../../../lua/standard/selection/constraints.lua) replaces the callback with `where = true`. The [compiled program links](../../../lua/standard/symbols/records.lua) preserve what each program uses. The [filter compiler](../../../lua/standard/selection/filter.lua) can assert a narrower result through an explicit concept and its parent chain.

**Consequence for design.** Preserve required relationships, alternatives and exclusions where the designer expresses them. Use those relationships for explanation and safe narrowing. For an opaque condition, run its predicate and report only what its contract establishes. An inspector following call links alone would have no basis for deciding which way the test went.

## 2. What does “this turn” qualify?

The requested default starts with current enemies. For each, test whether its identity occurs as the **source** of an Attack in the chosen period. The fact declares `subject = "source"` and `identity = "id"`. Publisher 1 submits an attack by 4 against 6. Neither the publisher nor the target qualifies from that attack.

```lua
local turn = S.HistoryCurrent(opening)
local attacked = S.Did(attack, turn)
local attackers = S.Filter(enemy, attacked)
local did = S.Did(enemy, attack, turn)
```

The [history reader](../../../lua/standard/history.lua) can use indexed counts for a subject or inspect matching occurrences with a predicate. The [native journal](../../../src/runtime/storage/history.cpp) tracks argument buckets, field changes and lifetimes. The boolean now uses a first-match test over the population. An ordered source may still supply its own list. The example also uses `requires = attacked` for a named target selection and verifies both lists against each other.

| State, viewed by player 1 | Enemies now who attacked | Live combatants controlled by an opponent when they attacked | Hostile attack occurrences |
| --- | --- | --- | --- |
| 4 attacked 6 twice | 4 | 4 | 2 |
| 4 transferred to player 1 | none | 4 | 2 |
| 7 attacked while friendly, then transferred to player 2 | 7 | 4 | 2 |
| 4 left play | 7 | none | 2 |
| Next turn began | none | none | 0 |

**Changing only one read changes the question.** On a fork, 4 became a structure after attacking twice. Moving the controller read to `row:at` left the outer Combatant test in the present. Both lists became empty. The journal still counted two hostile attacks. This count relies on Hit requiring a combatant at publication and a fixed player roster. The [condition implementation](../../../lua/standard/state/condition.lua) already reuses subject-local field expressions at another time. Applying an entire relationship across several subjects at a prior occurrence needs a broader contract.

**A period needs its own meaning.** Before the first BeginTurn there were no matches. After EndTurn the previous matches remained until the next BeginTurn. `HistoryCurrent(opening)` means since the latest opening. For alternating turns, `S.Period(opening, closing).this` now stops at the close. A game can also use its [clock's active visit](../../../lua/standard/time/clock/visits.lua). A completed or nested interval has different boundaries.

## 3. Which part of an execution belongs in History?

The [perspective check](perspective.lua) runs one DoubleHit command. The same fighter attacks the same target twice. In one version the command performs both attacks directly. In the other it calls a helper procedure for each. Both versions use the same Attack definition.

| Observation | Direct | With helper |
| --- | ---: | ---: |
| Journal entries added by the command | 12 | 16 |
| Completed orders | 1 | 1 |
| Attack occurrences | 2 | 2 |
| Distinct current enemy attackers | 1 | 1 |

Calling the helper changes the trace. The author can still ask for Attack by name. Counting commands, revisions, journal rows or matching pairs of participants would each give a wrong answer for at least one question.

The experiment also changes the game rule independently. With Enemy restricted to combatants, transforming the attacker into a tower removes it from the current attackers and prevents Mark. With Enemy extended to all opposing permanents, it remains selectable and Mark succeeds. Both versions retain the same two earlier attacks. Changing control disqualifies it in both versions. Retirement prevents using its old identity as a live subject. The player history still identifies the attacks.

The game discloses source and target to player 1, source alone to player 2, and no attacks to player 3. The two equal attacks retain distinct occurrence references. The check repeats the comparison after restore and replay. These are synthetic disclosure choices for the experiment.

### What the author currently has to know

| Intent | What works today | Remaining work for the designer |
| --- | --- | --- |
| Define and find an Enemy | Use `Std.Filter(Enemy)` for the list and `Enemy(unit)` for a concept check. | Define the relationship once. Choose a [named selection](../../../lua/standard/selection/filter.lua) when a specific population or order matters. |
| Explain a classification | The [catalog](../../../lua/standard/symbols/catalog.lua) links explicit refinements and programs. | Follow `via` to a generated members query and back to its owning relation. The declaration alone cannot explain an arbitrary predicate. |
| Follow an Attack in play | [History queries](../../../lua/standard/history.lua) evaluate rules. [Occurrence inspection](../../../lua/history.lua) follows an individual execution. | Choose the event that represents the game meaning and supply its subject role once. Choose a period once. Historical field reads beyond current membership still need an explicit predicate. |
| Display permitted attacks | A [route or fact projection](../../../lua/viewer/view.lua) can publish a row per occurrence. [Receipts](../../../lua/viewer/receipts.lua) preserve authorized links. | Decide disclosure, then manage input extraction and reference translation for custom rows. The latter is mechanical work when the roles and visibility are already declared. |
| Inspect the raw evidence | [Setup records](../../../lua/records.lua) are available through `session:record`. Play uses `session:entry` for a journal position and `session:occurrence` for a retained event. | These interfaces serve trusted tools. The word “record” already has a specific meaning in the binding. An author asking for History should have no reason to choose between them. |

## Authoring contract and remaining proposals

The following [public calls](../../../docs/standard.md#ask-about-a-group-or-its-history) work with a declared subject and period.

```lua
local filter, did, any = S.Filter, S.Did, S.Any
local Turn = S.Period(BeginTurn, EndTurn)
local enemies = filter(Enemy)
local structures = filter(Opposing, Structure)
local attackers = filter(Enemy, did(Attack, Turn.this))
local attacked = any(attackers)
```

1. **Make named definitions usable as sources.** Resolve a declared population or a compatible parent population. Keep its order and scope. Use the live world for a world-scoped concept. Require a choice when multiple populations or perspectives remain possible. A rule that already has a candidate should use the same definition to test it.
2. **Keep the event role and period on their owners.** Use the designated source when present. Ask for the role when several are plausible. Let the same criteria produce existence, distinct instance IDs or matching occurrences. Two attacks by one instance yield one instance and two occurrences.
3. **Specify the time of classification independently of the event window.** Preserve current membership for the requested default. An explicit event-time version must move every relevant read, including controllers and team relationships, or identify the unsupported dependency. Return historical identities for departed subjects and check liveness before acting. Preserve participant disclosure at the existing player boundary.

**Evidence and next case.** The [five-role test](../../../tests/features/selection/contract_classification.lua) distinguishes inheritance, requirements, exclusions, optional inputs and action subjects in the compiled catalog. The positive and negative callbacks remain controls against overclaiming. The [question tests](../../../tests/features/selection/contract_questions.lua) now compare booleans, counts and live IDs for the same event and period. Full classification at the time of the event remains open.

## Reproduce

From `libs/strata` with a matching native build, run the following on macOS. On Linux use `build/libstrata.so`.

```sh
luajit engineering/audit/queries/run.lua build/libstrata.dylib
luajit engineering/audit/queries/perspective.lua build/libstrata.dylib
luajit tests/features/history/projection/contract_temporal.lua build/libstrata.dylib
```

The checks cover a small synthetic rulebook, three viewer policies and the existing previous-turn and late-arrival cases. They leave arbitrary predicate inference, performance on a large world, other disclosure rules and coverage of every retention policy open.
