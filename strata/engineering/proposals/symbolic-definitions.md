# Strata Symbolic Definitions

> Historical references to external game files and commands use the original sandbox layout.

**Design proposal for review | 15 December 2026**

Companion to [Strata Engine Design](../goal/engine-design.md), especially Chapter III, sections 2, 4, 5 and 9. This proposal leaves the approved goal and its implementation order intact. All new Lua syntax below is illustrative.

> Declare each game concept once. Give it a stable identity, a contract and an owner. Let authors compose those declarations by reference. Carry the same meaning through validation, native execution, inspection and replay.

## 1. Where the game meets the engine

A card can ask for `Move(mover, destination)`. The game defines who can move, what blocks entry and which permissions apply. Strata supplies the machinery to check that request, choose an applicable grant, commit the result and explain what happened. Every caller inherits the same rules.

| Owner | Responsibility |
| --- | --- |
| Content | Compose exported rules into cards, abilities and effects. Bind inputs and specify choices, timing and costs. |
| Game rulebook | Define nouns, roles, actions, relationships, legality, exceptions and consequences. Choose what players may see. |
| Strata public API | Link and inspect definitions. Offer reusable structures and mechanics for zones, grids, clocks, membership, timing, payment, intervention and settlement. |
| Native kernel | Enforce admitted programs, authority, transactions, indexing, suspension, history and deterministic mutation. |
| Host and tools | Submit authorized requests and render detached results. Use the same contracts for editors, reports, bots and previews. |

## The change to approve

Extend the existing public definition and compilation path. Give both rules and abilities first-class declarations. Keep Lua as the initial authoring language. Expose the same contracts to other front ends. An editor can help compose a rule, but only the admitted game decides its outcome.

**One reference, several uses.** `Move` names an action. `Move(mover, destination)` describes a request. `Prevent(Move)` designates what a prevention rule can intercept. The action keeps its identity when it shares an implementation with another action.

**Review test.** Starting at one line on a card, can we find the rule it invokes, every other user of that rule, the exact invocation in a match and the evidence for that decision? Can we change the rule in one place and have all those consumers agree?

---

# What a definition means

## 2. Give meaning its own identity

Two operations can accept the same arguments, call the same position primitive and produce the same board. Move and Teleport still have distinct identities. A rule can prevent Move, observe every relocation or react to entry. Each statement names the boundary it cares about.

| Reference | Meaning and lifetime |
| --- | --- |
| Definition | A named, reusable contract such as Move. Stable across uses. The prepared catalog owns its identity and implementation. |
| Binding | A parameter, choice or result local to a declaration. Each invocation supplies its own value. Reusing a local name in another fragment is safe. |
| Subject | An entity, representation or visit in a match. A rule chooses which identity matters when something leaves and returns. |
| Occurrence | One actual execution with its own controller, cause, arguments, results and disposition. A copy has its own occurrence and a link to its parent. |

## Three questions for every input

**What can be known at setup?** A selector may produce one Spot. Its anchor may require a Spot. A collection cannot silently fill that slot. Declare nominal identity, subtype, representation, cardinality, optionality, ordering and distinctness wherever they affect compatibility.

**What can this caller do?** Declare who supplies a value, its scope and visibility, and whether it can be read, chosen, modified or invoked. A reference carries meaning. The authorized execution context supplies permission.

**What must be true now?** Control, occupancy and available resources depend on the match. Even a well-typed target can become illegal. Point consumers to the authoritative live check. Declare whether each value is live, captured, historical, derived, committed or revalidated. Specify what a copy inherits and what it recomputes.

**Example.** A damaged unit can be repaired. Its type establishes that it has durability. A live predicate determines whether it needs repair. The acting player’s relationship to it determines who may authorize the work.

## Keep the language small

Lua supplies ordinary values, modules and local variables. Strata owns the contracts needed to compose, validate and explain game behavior. The game defines the actual predicates. Generate editor hints from the contracts where practical. A second language should be able to submit the same declarations without reproducing Lua semantics.

---

# First proof / an independent game

## 3. Prove that shared behavior preserves identity

Use a courier game with parcels, carriers and depots. A carrier can deliver a parcel to a reachable depot with room. A supervisor can reroute a parcel to a depot. Both actions transfer custody. Only delivery earns credit. The base game must work before any expansion is installed.

```lua
local Deliver = Action {
    inputs = { parcel = Parcel, to = Depot },
    requires = { CarriedByActor, Reachable, HasCapacity },
    perform = TransferCustody,
    publishes = Delivered,
}

local Reroute = Action {
    inputs = { parcel = Parcel, to = Depot },
    requires = { Supervisor, HasCapacity },
    perform = TransferCustody,
    publishes = Rerouted,
}
```

The named requirements bind to the declared inputs. The trusted invocation supplies the actor. A rule observing custody transfers sees both actions. A listener subscribed to Delivered sees only the first.

## Use the same contract five ways

| Surface | Observable proof |
| --- | --- |
| Authoring | Link a new reward to Delivered. Reject a Depot where a Parcel is required. Locate the mismatched argument and both declarations. |
| Interaction | Select a destination, suspend, accept an authorized reply and resume the original request. Reject stale input without spending a permit. |
| Query | List destinations and check one proposed depot. A full depot returns the failed capacity requirement. No speculative effect runs after a definitive rejection. |
| Evidence | Find the exact transfer, effective depot, authority, awarded credit and originating action. A prior transfer of the same parcel cannot satisfy this request. |
| Intervention | Redirect a delivery after selection. Check the effective depot again. A permit that waives reachability cannot waive capacity. |

**Independent extension.** Freeze the API. Give a second author the public catalog and API. Add a one-use permit and a response that fills the selected depot. Change capacity once. Compare the tool, preview, submission, receipt and restored branch. Record any private fact the author had to rediscover.

---

# How Strata should link and run it

## 4. Make the definition graph a compiler product

**Declare.** Let a module publish named definitions with public contracts and private implementation details. Use versioned package exports as stable keys, such as `courier.Deliver`. Keep labels, source locations and Lua addresses out of saved identity. Give local bindings lexical scope and a deterministic slot within their program.

**Link.** Register exports, resolve direct and forward references, then validate arguments, results, constraints, authority and scope. Reject duplicates, unresolved or ambiguous names, illegal inheritance cycles, unavailable results and references escaping a branch. Allow a legal feedback loop only under a declared progress or termination policy.

**Compile.** Lower resolved calls once to the existing typed programs and indexed lookups. Preserve the operation identity across convenience expansions. Admit through the native catalog. Share immutable definitions across matches and forks. Keep authoring callbacks, source parsing and dependency traversal out of live execution.

## What a consumer can ask

| Proposed operation | Contract |
| --- | --- |
| `describe(symbol)` | Kind, owner, stable key, source location, parameters, result shape, visibility, timing and dynamic decision entry point. |
| `uses(symbol)` | Direct links with their purpose and source location. Distinguish extends, requires, reads, invokes, publishes and intercepts. |
| `usedBy(symbol)` | Reverse lookup from the same edges, including unused exports. Allow bounded transitive traversal with cycle detection. |
| `explain(occurrence)` | Follow actual causes to the definition, applied rules, interventions and receipts. Respect the caller's visibility. |

For a bad anchor, report the ability, argument path, expected Spot, supplied Player and declaration location. A missing description grants no authority.

**Keep possibility and history separate.** An operation may publish a fact. Only the journal can say it did. A dynamically chosen program may have several possible consumers. Report that uncertainty and record the actual choice when it runs. Never infer a relationship from spelling or final state.

**Compatibility.** Resolve legacy names at the import boundary into the same symbols. Version the public schema and fingerprint executable inputs. Restore a suspended match only against a compatible catalog or an explicit migration. Reject a mismatch before mutation. Renaming a display label must never retarget a reference.

---

# Implementation order

## 5. Establish the shared path first

**A. Capture the failure.** Start with the [existing delivery fixture](../../tests/features/authoring/content/semantics.lua). Define two operations with identical arguments, add dependent choices and trace each declaration to its consumers. Record exactly what the [current description API](../../docs/semantics.md) and native evidence can and cannot prove. Save behavior, diagnostic and timing baselines.

**B. Extend the public contract.** Add reference identity and typed local bindings to [declarations](../../lua/standard/definition.lua) and [content](../../lua/standard/content.lua). Carry links through [admission](../../lua/admission.lua). Derive descriptions, reverse indexes and diagnostics from the same resolved representation. Preserve existing authoring calls. Publish equivalent inspection through the [C boundary](../../include/strata.h) where independent consumers need it.

**C. Prove native execution.** Run the courier fixture through Lua and a direct C caller. Compare outcomes and causes. Exercise the public distribution with authoring tools absent after loading. Extend the [native catalog](../../src/catalog/model.hpp) only for a demonstrated missing guarantee. Avoid a second evaluator or independently maintained registry.

## Then migrate each mechanic in the approved order

| Family | Required proof before moving on |
| --- | --- |
| 1. Ability lifecycle and timing | Compose activation, allowance, lifetime, scheduling and interruption. Preserve earned work after source loss according to the declared policy. |
| 2. Priority and resolution | Nest clock scopes, priority windows, Stack entries and private choices. Restore the exact parent after interruption. Keep pending and resolving identities distinct. |
| 3. Payment and commitment | Use an ordinary action as a cost. Track payer, reservation, partial commitment and compensation. A rejected preview cannot consume anything. |
| 4. Intervention and modification | Order competing grants, redirects, replacements, prevention and continuous contributions. Recheck effective inputs and account for the selected grant only. |
| 5. Settlement and treatment | Capture reactions before removal, treat a group, stabilize and admit work before priority. Distinguish failure, fizzle, cancellation, expiration and termination. |

For each family verify an isolated case, an independent game and a standalone consumer. Freeze the contract and try a new composition. Retire superseded paths only after equivalent callers, disclosure, suspension and replay are verified.

---

# What an author should write

## 6. Declare the vocabulary, then use it

These sketches use exported symbols for fields, rules, costs, timing and attributes. The game supplies their meaning. Text and amounts stay literal.

```lua
local Spot = Concept { where = Fields.IsSpot }
local SpotsWithinAwareness = Pattern {
    space = Arena, offsets = Awareness, subject = Spot,
}
local SpotInRange = Selector { from = SpotsWithinAwareness }
local AdjacentSpot = Selector { from = Adjacent }
```

Infer result and anchor types from the pattern and relation. A `Target` picks one Spot. `On` queries the group there.

## Alta / Lightning Surge

```lua
local first  = Target(SpotInRange)
local second = Target(AdjacentSpot, first)

local LightningSurge = Ability {
    name = "Lightning Surge", timing = Timing.Action,
    costs = { Exert(), Aura(6) },
    targets = { first, second },
    effects = {
        DamageEach(On(first),  2, Electric),
        DamageEach(On(second), 1, Electric),
    },
}
```

Bind both Spots at declaration. Evaluate each `On` when its step runs. A late arrival (`quali/tests/suites/gameplay/abilities/runtime/gameplay_ability.lua#L150`) must take the hit. Preserve order, individual Damage receipts and the enclosing Ability.

## Qureen / Re-adjust

```lua
local paid = Discard(1)
local Readjust = Ability {
    name = "Re-adjust", timing = Timing.Swift,
    costs = { Aura(8), paid },
    effects = {
        ReplaceAwareness(Self, AwarenessOf(paid.card)),
        If(IsAgent(paid.card),
           Grant(Self, AbilitiesOf(paid.card), Until(Round.End))),
    },
}
```

Read the Card from this commitment, even after another discard. Only the grant expires at round end. Check both branches against Qureen's original program (`quali/content/cards/champions/p00000295_p00000299.lua#L131`).

---

# Acceptance and rollout

## 7. What must survive the rewrite

Use earlier work to identify questions worth asking. The design earns its place by answering them for more than one game.

| Clue in the original source | Test the new model must pass |
| --- | --- |
| Type capabilities (`quali/src/game/things/concepts.lua`) | Reject controller access on a printed definition. Accept an authorized read from the live occurrence. |
| Spatial contracts (`quali/src/schema/game/spatial_relations.lua`) and role qualifiers (`quali/src/game/roles/selection_qualifiers.lua`) | A Spot anchor and a controller perspective have different roles. Change control without changing ownership. Keep historical and live answers distinct. |
| Typed payment references (`quali/authoring/compiler/resolution/references.lua`) | A later payment cannot replace an earlier committed result. A group cannot fill a single-subject input. |

## Replace the paths that lose meaning

The sandbox selectors (`quali-on-strata/games/quali/definitions/abilities/filters.lua`) use linked bindings. Target inspection (`tests/support/book/targets.lua`) follows `Symbols.describe` and `Symbols.usedBy` for the declaration, input, anchor and owning ability. Resolution choices use the same index.

## Evidence required for acceptance

**Correctness.** Append two fragments with the same local result name. Prevent the first hit, copy the edited ability, retarget the copy and suspend it. Restore and replay. Check each scoped result, parent link, receipt, player-visible decision and unchanged original. An unauthorized viewer learns no private candidates.

**Performance.** Repeat the [existing workloads](../benchmarks.md) with 50,000 definitions, 100,000 entities and a 1,000 by 1,000 grid. Separate linking time and memory from warm lookup, rejection, invalidation and execution. Report median and tail latency, cache reuse and work touched. Repeated identical queries must reuse the decision, including rejections. Assert no path rebuild or graph walk on a cache hit.

**Extensibility.** Apply the [composition audit](../audit/design-tests.md) with fixed engine and rulebook versions. Report how many attempts required content, rulebook, authoring, mechanics or kernel changes. List unresolved combinations, duplicate paths retired and every game-specific engine branch. Require zero such branches. Keep corpus coverage and throughput separate.

**First review milestone.** Demonstrate the courier expansion, its dependency report and a saved decision through the public API. Then repeat with the two authored abilities and compare observable outcomes with the original headless game.
