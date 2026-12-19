# Strata implementation guide for engine and game authors

**Normative · Approved 16 December 2026**

This guide governs implementation and review in Strata, its standard library and every game built on it. Apply it alongside [Chapters III and IV](engine-design.md#iii-expressive-completeness-and-composability) and [Complete game concepts](game-library.md). “Must” states a requirement. The Quali example illustrates the contract without prescribing another game's terminology or policy. Track implementation gaps in the [ownership audit](../audit/ownership.md).

## 1. Start with what the author means

**An author declares a concept because it matters to the game. That decision alone is sufficient reason to preserve it.** The author owes no demonstration that it needs a unique algorithm, a new field or a second consumer. Strata owes the author a way to declare it once, compose it by reference and follow it through play.

An author should be able to say “this is an Attack of magnitude 3 with Seeking” and finish the declaration. The backend must do the work implied by those choices. A second author should be able to follow Seeking to its definition and use it again without learning how the first Attack was compiled.

Fragmentation happens in both directions. Several handlers can implement the same rule independently. A single general handler can also discard the distinctions the author made, forcing every later consumer to reconstruct them. Both failures distribute responsibility for meaning across the codebase.

**Consolidate repeated work. Preserve authored distinctions.** Ask two questions independently in every review.

1. What did the author designate as a distinct thing, and what must remain true of it?
2. Which part of the work can an existing mechanism perform for all compatible declarations?

The first answer governs identity. The second governs implementation. A new concept can require zero new engine code.

## 2. Treat a declaration as a typed object

Every declared concept must have a definition with stable identity and an explicit contract for its kind. Treat that definition as a typed struct. Its fields, valid relationships and available operations have declared meaning. A Lua table, a native record and an editor form can express the same definition. Their storage layout has no authority over the game's vocabulary.

This applies to a named operation, a modifier, a cost, a timing rule, a relationship, a piece and a locally authored ability. Each has its own kind of contract. Strata's existing [membership predicate](../../lua/standard/rulebook.lua) answers whether a subject qualifies. Many authored concepts need no membership test. A value such as the amount `3` is a typed argument. It needs no independent public registration.

### What a definition must settle

| Question | Required answer, where applicable |
| --- | --- |
| What is it? | Its owning vocabulary, stable identity, kind, purpose and public or local scope. Keep labels and historical spellings separate. |
| What may I supply? | Named roles, accepted types and representations, number and order of values, constraints, defaults and who supplies them. |
| What does it do? | The rule it owns, the definitions it composes, what it contributes to its parent and which operations it delegates. |
| What can use it? | Compatible parents, permitted refinements, exposed capabilities, restrictions and the policy for conflicting contributions. |
| What comes out? | Results, possible occurrences, their types, their scope and the boundaries at which they may be observed or changed. |
| When and by whom? | Evaluation time, lifetime, authority, visibility, rechecks and the owner of each decision that depends on live state. |

The library must supply what follows from the kind. A rulebook supplies decisions unique to the game. Content supplies the variation at this use. Derive facts already implied by another field or reference. Never require authors to fill out this table by hand for each card.

Following a reference must lead to a definition that explains its purpose and points directly to its policy and delegated work. A registration entry whose meaning can only be learned by finding every switch on its name fails this test. A concept can live beside related concepts in one module. It needs no dedicated file, class, runtime allocation or event stream.

### Decide what counts as the same thing

| Author's decision | Implementation obligation |
| --- | --- |
| Two independently declared concepts happen to have identical bodies | Keep two identities. They may share one compiled program. A reference to one must never match the other merely because their bodies agree. |
| Two spellings deliberately name the same concept | Record the alias at the vocabulary or import boundary. Resolve both to the same definition. Keep a supplied spelling for source display when useful. |
| A named composition has its own purpose | Preserve the whole and its constituents. A rule can address the whole or a particular part according to its contract. |
| A convenience form supplies defaults | Expand through the ordinary definitions. Expose the defaults and any overrides. Preserve the source form without inventing additional gameplay authority. |
| A compiler produces an index, flag or helper | Derive it from its owner. It cannot acquire a second policy, a public identity or an independent write path by accident. |

An explicit declaration decides equivalence. Similar names, matching fields, shared effects and equal end states cannot decide it. Where the game has left the distinction unresolved, record the question before normalizing the data.

### Keep identities at the right lifetime

| Identity | Example | Required guarantee |
| --- | --- | --- |
| Definition | The reusable Attack chain | One immutable meaning within a compatible catalog. Reuse it across cards, matches and forks. |
| Application | The use of Attack with 3 and Seeking inside one printed ability | Preserve its owner, bound arguments, children and local results. Two identical uses remain independently addressable. |
| Instance or binding | A particular Giant Scorpion and its bound second ability | Keep mutable state and authority local to that source. Another copy shares the printing and retains its own state. |
| Invocation and occurrence | One activation and the Damage it actually causes | Identify each attempt and actual outcome, including its cause, decisions, interventions and disposition. Repeated uses never borrow an earlier receipt. |

Give exported definitions stable, qualified references. Give inline definitions and applications identities scoped by their owner. Derive local identities when the enclosing contract makes them unambiguous. Require an explicit key or migration when an edit would otherwise retarget a retained reference. A position in a versioned printing can identify a slot within that printing. An unrelated insertion must never redirect a saved decision to a different ability.

Keep definition identity separate from catalog compatibility. A display rename, file move or different memory address cannot change meaning. Incompatible changes require an explicit migration or refusal before resuming work. A copy retains its origin and receives its own mutable decisions. The game specifies what is captured, inherited, recomputed or revalidated.

## 3. Giant Scorpion is the reference case

Quali's released printing (`games/quali/content/released/roster.lua#L10`) declares an Agent with two abilities. Here is the ability portion with the library names in scope. The card's stats, affiliations and spatial pattern stay on the printing.

```lua
local P = require("games.quali.definitions.library")
local Ability, Timing, Cost = P.Ability, P.Timing, P.Cost
local Attack, Seeking = P.Chain.Attack, P.Modifier.Seeking

local abilities = {
    Ability.Deploy { costs = { Cost.Aura(14) } },
    {
        name = "Seeking Attack [3]",
        timing = Timing.Swift,
        costs = { Cost.Exert() },
        chain = { Attack(3, Seeking) },
    },
}
```

**This is enough information from the card author.** The first slot uses a complete Deploy ability. The second is a complete, locally defined ability even though it has no separately exported constructor. It must receive the same typing, identity, inspection and runtime guarantees as a reusable ability. The author can choose either level of composition on the same card.

### What the backend must understand

The following is a reading of the typed relationships. It is an expected inspection result, with descriptive names in place of internal keys. The author should never have to supply a second version of the card in this form.

```text
Giant Scorpion  ·  printing c00000037
├─ ability 1  ·  uses Deploy
│  └─ cost  ·  Aura, amount 14
└─ ability 2  ·  locally defined, printed as “Seeking Attack [3]”
   ├─ timing  ·  Swift
   ├─ cost  ·  Exert
   └─ uses Attack
      ├─ contributes the Attack family to the enclosing ability
      ├─ modifier  ·  Seeking
      └─ strike  ·  DamageTarget, supplied by the numeric form
         ├─ target  ·  one Permanent, subject to the applicable targeting rule
         └─ requests Damage  ·  amount 3, recipient bound to this target
```

Read the tree as a set of relationships. The Attack application refers to the shared definition of Seeking. It does not own a private copy. Swift and Exert belong to this ability. Deploy's Aura obligation belongs to the other ability. A possible Damage request is no evidence that anyone was hit.

| Follow this reference | What the author must find there |
| --- | --- |
| Deploy (`games/quali/definitions/abilities/library.lua`) | A reusable ability with its usual timing and entry behavior. This printing designates the price of 14 Aura. |
| Attack (`games/quali/definitions/compositions/chains.lua`) | A chain that accepts a strike or a magnitude and compatible modifiers. The numeric form selects DamageTarget. It contributes the Attack family (`games/quali/definitions/rules/actions/families.lua`) for classification. The family and the chain answer different questions. |
| Seeking (`games/quali/definitions/abilities/operations.lua`) | A modifier with its own identity, the places it can apply and its relationship to the targeting policy (`games/quali/definitions/rules/actions/attributes.lua`). Its effect on eligible targets must be discoverable from this reference. |
| DamageTarget (`games/quali/definitions/compositions/chains.lua`) | A target binding and a Damage request using that binding. A Cast can reuse this strike without acquiring the Attack family. |
| Damage (`games/quali/definitions/rules/health/actions.lua`) | The ordinary game action with its own checks, possible intervention and result. The requested amount, applied amount and resulting state remain distinguishable. |

**One modifier, two spellings.** Quali's terminology record (`quali/docs/renaming-reference.md#L80`) and card text notes (`quali/docs/card-text-changes.md#L74`) identify Seeking as the name for the former Range modifier. The example uses the overlay's existing Attack spelling. Preserve one modifier identity across the legacy `range` key and Seeking. Keep it distinct from the spatial meaning of “in range”, the resulting target filter and the Attack that uses it. A ranged filter alone cannot prove that an author chose Seeking.

### How the rulebook author defines the pieces

The card author sees one short call. The rulebook author needs a precise contract for each piece. Here is the minimum shape an independent editor should be able to discover. This is descriptive notation, with no proposed change to Lua syntax.

```text
Attack     · effect chain
  strike      exactly one of Magnitude or compatible StrikeChain
  modifiers   zero or more compatible AttackModifier references, in supplied order
  default     a Magnitude supplies DamageTarget with that amount
  contributes Attack family to the enclosing ability

Seeking    · attack modifier
  applies to  the Attack application that receives it
  policy      use Quali's ranged refinement for eligible target selectors
  preserves   the strike's subject type, amount and unrelated constraints
```

Here, “compatible” must resolve to a check the editor and compiler can both use. A targeted strike can expose a refinable selector. An area strike may have no target slot. Applying a modifier must never manufacture a target or erase an independent restriction. Quali decides which combinations are meaningful. A documented restriction must produce an intelligible rejection.

The game author should be able to define another modifier using the same targeting policy. If the author declares it independently, a rule asking for Seeking must still select only Seeking. A rule asking for the shared policy may select both. This is the difference between testing identity and testing a capability.

### What changing one declaration should do

* **Remove Seeking.** In a test printing, change only the call to `Attack(3)`. With all other requirements satisfied, an Aerial, non-Spectral target in range drops out of the legal choices under Quali's targeting rules (`games/quali/definitions/rules/cards/objects.lua#L155`). Keep the same amount, timing, payment and Attack family. Leave the old title in the test deliberately. A printing check may report a mismatch. The title cannot restore Seeking.
* **Add Spark.** Caustic Millipede (`games/quali/content/released/roster.lua#L91`) already uses `Attack(4, Seeking, Spark)`. It shares the same Attack and Seeking definitions. Spark and 4 are the additional designation and changed argument. No new combination handler, targeting branch or reverse lookup table is warranted.
* **Choose a different strike.** `Attack(DrainTarget(2), Seeking)` still carries Seeking. The strike delegates to Life Loss and Life Gain. Inferring Attack from Damage would miss this case. Inferring Attack from every DamageTarget would also misclassify a Cast.
* **Use a prefab.** With matching terms, `Ability.SeekingAttack(3)` must agree with the inline second ability on gameplay, targeting, evidence and intervention. Inspection may identify the prefab as the source of defaults. Giving this combination a distinct game identity requires an explicit game decision.

### Why a flat list of references is insufficient

Before adoption, inspection of `Ability.c00000037.2` through [Symbols.describe](../../lua/standard/symbols.lua) returned these selected references from the prepared match.

| Site on the ability | Referenced definition |
| --- | --- |
| `chain.1` | `EffectChain.Attack` |
| `chain.2` | `EffectChain.DamageTarget` |
| `attributes.1` | `Attribute.range` |
| `targets.target` | `Selector.ranged` |
| `effects.1.inputs.1.name` | `Action.Damage` |

These are useful references. Expansion (`games/quali/definitions/abilities/body.lua`) collected the chain definitions and merged their terms into the ability. Linking (`games/quali/book/link.lua`) recorded chain uses on that ability. The described Attack and DamageTarget contracts exposed no argument fields. The attribute exposed `ranged = true`. An independent reader of these records could list the participants but could not follow an Attack application to its modifier argument, its chosen strike and the strike's own target. For this shape, the reader would have to know how the builder expanded this particular combination.

**The required repair belongs where the relationship is first lost.** Preserve the typed application when the author supplies the arguments. Derive the efficient fields and indexes from it. Adding a second pass that guesses parentage from the order of this list would repeat the failure. See [Symbolic definitions](../proposals/symbolic-definitions.md) for a proposed linking approach. This guide specifies the observable result independently of that proposal.

## 4. Divide the implementation work

| Owner | Decision or work it owns | Sign that responsibility has leaked |
| --- | --- | --- |
| Content author | Choose the pieces, their values, order and the exceptions on this item. Define local behavior through ordinary composition. | A card repeats a targeting algorithm, installs a listener by hand or writes redundant family and modifier flags. |
| Game rulebook | Define game vocabulary, compatibility, targeting, defaults, timing, consequences, visibility and conflict policy. | Changing Seeking requires edits to card builders, a client and an executor. |
| Strata authoring and standard library | Supply typed construction, scoped references, validation and all reusable work implied by chosen mechanics. Derive descriptions, dependencies and executable contracts together. | A game must maintain a mirror catalog, reverse index or custom prompt builder just to use an ordinary declaration. |
| Native execution | Admit compatible programs and enforce the declared checks, authority, ordering, transaction boundaries, suspension, history and replay. | The kernel branches on Giant Scorpion, Seeking or another game-specific identifier. |
| Hosts, tools and clients | Present permitted descriptions, ask authorized questions and submit decisions. | A view reconstructs eligibility from a title, flags or a private simulation. |

### Implement a concept in this order

1. **Write the smallest use first.** State what the author intends to say. List the decisions the author should never have to repeat. Try the existing public contract. Identify the first lost distinction or repeated obligation.
2. **Define the vocabulary at its owner.** Give the concept an explicit kind, contract and stable reference. Put its meaning and policy together or link directly to the responsible rules. Have assembly connect the definitions once. Sibling features must not coordinate one another.
3. **Bind each application before expansion.** Resolve references by identity and validate the actual supplied roles. Preserve nesting, multiplicity, order, scope and the source of defaults. Distinguish a modifier on one child from a contribution explicitly exported to its parent. Reject conflicting contributions unless the game declares how to combine them.
4. **Reject what can be known at setup.** Check wrong kinds, foreign namesakes, duplicate identities, ambiguous references, impossible counts and out-of-scope results. Identify the owner, argument path, expected contract and supplied value. For example, passing Swift as the second argument of Attack must identify the modifier slot and the supplied Timing. Never silently drop it.
5. **Compile once.** Generate the executable plan, lookup indexes and inspection relationships from the same resolved declarations. Intern shared bodies, flatten instructions and cache answers where useful. Preserve enough information to follow every meaningful application in both directions. Live execution must work with the authoring environment absent.
6. **Let the chosen contract do the work.** Derive choices, prompts, previews, validation, commitment and rechecks from the same constraints. A well-typed target can become illegal. The game specifies when to recheck and what follows. Strata enforces that decision across callers. Preview cannot spend, mutate or grant authority.
7. **Retain what happened.** Record the effective inputs, cause, applicable rules, decisions and results at the boundaries the game declares. Keep authored, currently effective and historically applied facts separate. A later grant of Seeking cannot rewrite the printing. Its expiry cannot rewrite an earlier hit.

Use the existing owner whenever it can express the distinction. Before adding engine machinery, show the smallest failing composition, the missing guarantee and an independent use. When replacing a path, account for its callers, migrate compatible imports through the same definitions and retire superseded behavior. Preserve deliberate variations.

## 5. Decide whether the work is complete

A reviewer must be able to answer the following through the authorized public surfaces with the implementation hidden. Record the actual evidence and remaining gaps in [engineering progress](../progress.md) and the [ownership audit](../audit/ownership.md). These are acceptance cases for implementation and review. A passing playthrough covers only part of them.

| Review | Evidence required |
| --- | --- |
| Authoring | Follow the printed second ability to its Attack, magnitude, Seeking, strike, target and Damage. Follow Seeking back to the exact applications on both Scorpion and Millipede. Identify a valid unused definition. Reject a same-spelled foreign modifier. |
| Interaction | Use two Scorpions. Suspend one during target selection. Restore it and accept only the authorized reply for that binding. Charge Exert once on the proper source. Leave the other's state and the Deploy obligation alone. |
| Query | Explain why an otherwise eligible Aerial target is available with Seeking and unavailable without it. A Spectral target still fails the ranged restriction. Compare preview and submission against these explicit expectations. A restricted viewer learns no private candidates. |
| Evidence | Trace one actual Damage back through its particular strike, Attack application, printed ability and live source. Distinguish printed Seeking from a live grant. A prevented proposal must never be reported as applied Damage. Preserve the explanation through replay. |
| Intervention | Where rules allow it, change the target of a copy and prevent its Damage. Recheck the replacement target. Keep the copy's cause and disposition separate from the original. Affect only the scope named by the intervention. |

For any authoring feature that establishes an identity, apply QNTK’s [independent agreement tests](../../../../docs/identity.md#independent-agreement-tests-for-authored-identity) before closing the work.

### Tests that expose fragmentation

* **Break a link without changing the outcome.** In a test fixture, remove the modifier-to-application relationship while preserving the effective filter. The inspection test must fail even if the same target takes 3 Damage. Derive the expectation directly from the authored example.
* **Repeat a part.** Compose two legal uses of the same strike with independent targets. Give both the same local result name. Prevent the first and allow the second. Each result must lead back to its own use. This test requires no assumption that Quali permits two family declarations on one ability.
* **Change one rule once.** Vary the targeting policy in a test rulebook. Existing content, a second consumer, the prompt, preview, execution and explanation must all agree without independent edits. Record any consumer that had to rediscover the rule.
* **Keep two meanings with one mechanism.** In the [courier example](../proposals/symbolic-definitions.md), Deliver and Reroute both transfer custody. Only Deliver earns delivery credit. A transfer observer sees both. A delivery observer sees one. Run it with the same Strata contract and no Quali vocabulary.

Start with the existing composition and replay (`quali-on-strata/tests/release/card_document.lua`) and repeated-use and targeting (`quali-on-strata/tests/release/instances.lua`) checks. Extend evidence at the missing boundary. Measure catalog cost and repeated lookup separately from correctness. A larger corpus or faster execution cannot establish that a distinction survived.

**Final review question.** Can a game author introduce a meaningful distinction in one place, use it in an unfamiliar combination, and trust every authorized consumer to understand it without teaching each consumer what the author meant?
