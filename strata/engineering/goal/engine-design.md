# Strata Engine Design

[Implementation roadmap](README.md)

The following two responses are preserved as approved on December 13, 2026. Their descriptions of current coverage refer to that discussion. Examples marked as proposals describe the intended API. [Chapter III](#iii-expressive-completeness-and-composability) was added on December 14, 2026 and governs implementation and verification across both chapters.

# I. Ability timing and settlement

Yes. And I think you're identifying a legitimate architectural shortcoming in the direction I've been taking Strata.

I've been very protective of the separation between the engine and the game implementation. In doing so, I may have pushed some genuinely fundamental responsibilities too far up into the game implementation.

**There is a difference between being game-agnostic and being mechanic-agnostic.** Strata should be game-agnostic. It should have a very sophisticated understanding of the mechanics that constitute this particular universe of games.

We established that fairly early on with the concept of a Zone. A Zone has fundamental properties that justify its existence in the engine regardless of whether the game calls it a Hand, Backpack, Graveyard, or Inventory.

The same reasoning applies to Ability timing, priority, resolution, and settlement.

## 1. The underlying fundamentals

Consider what an Ability actually is when we remove the game's terminology.

An Ability is a definition of an interaction that can be performed under certain circumstances, by some authority, with an understood lifetime, producing some effect.

Every Ability potentially has these properties.

| Fundamental | Question it answers |
|---|---|
| **Source** | Where does this Ability originate? |
| **Authority** | Who controls its performance? |
| **Eligibility** | Under what conditions is it available? |
| **Activation** | What causes it to become active? |
| **Timing** | When is it permitted to operate? |
| **Scheduling** | When does it actually execute? |
| **Interruption** | What other interactions may intervene? |
| **Commitment** | At what point has its performance been committed? |
| **Cost** | What must be satisfied or consumed? |
| **Selection** | What must be identified before execution? |
| **Lifetime** | How long does it exist or remain applicable? |
| **Effect** | What does it perform? |
| **Persistence** | Which resulting changes survive its execution? |
| **Settlement** | How is its completion or failure handled? |
| **Provenance** | What caused this particular occurrence? |

These are engine concepts.

Quali supplies the definitions that occupy them.

## 2. Ability types are actually combinations of fundamentals

I think the interesting realization here is that even the Ability types you've listed can be decomposed into a relatively small number of independent properties.

| Ability type | Activation | Allowance | Execution | Interruption |
|---|---|---|---|---|
| Action / Sorcery | Requested | Defined clock window | Scheduled | Permitted |
| Swift / Instant | Requested | Available priority | Scheduled | Permitted |
| Trigger | Event | Matching occurrence | Scheduled | Permitted |
| Immediate | Event or request | Upon eligibility | Uninterrupted settlement | Restricted |
| Static | State | While applicable | Continuously derived | Inapplicable |
| Continuous | Activation or state | While applicable | Maintained | Policy-dependent |
| Replacement | Proposed interaction | Before commitment | Transform proposal | Arbitration |
| Delayed | Prior interaction | Future occurrence | Policy-dependent | Policy-dependent |
| Scheduled | Clock | Defined boundary | Policy-dependent | Policy-dependent |
| State-based | State condition | Settlement boundary | Mandatory | Restricted |

The terminology is interchangeable to some degree. The underlying execution characteristics are what matter.

For example, why couldn't I have a Trigger that resolves immediately and prohibits responses? Or an activated Ability that can only be declared during a particular clock interval but resolves without allowing responses?

Those shouldn't require new engine features.

They should be combinations of existing properties.

## 3. Timing itself deserves a native system

I would now propose that Strata have a native **Timing** system.

```mermaid
flowchart TD
    Ability[Ability Definition]

    Ability --> Activation
    Ability --> Allowance
    Ability --> Scheduling
    Ability --> Interruption
    Ability --> Lifetime
    Ability --> Settlement

    Activation --> A1[Requested]
    Activation --> A2[Event]
    Activation --> A3[State]
    Activation --> A4[Clock]
    Activation --> A5[Proposal]

    Allowance --> B1[Priority]
    Allowance --> B2[Clock Window]
    Allowance --> B3[Condition]
    Allowance --> B4[Automatic]

    Scheduling --> C1[Immediate]
    Scheduling --> C2[Queued]
    Scheduling --> C3[Deferred]
    Scheduling --> C4[Maintained]

    Interruption --> D1[Open]
    Interruption --> D2[Restricted]
    Interruption --> D3[Exclusive]

    Lifetime --> E1[Occurrence]
    Lifetime --> E2[Duration]
    Lifetime --> E3[Conditional]
    Lifetime --> E4[Persistent]

    Settlement --> F1[Resolve]
    Settlement --> F2[Revalidate]
    Settlement --> F3[Expire]
    Settlement --> F4[Cancel]
```

All of these concepts can exist independently of Quali.

And importantly, the engine can understand their implications.

If something is exclusive, the engine knows that ordinary competing declarations are unavailable.

If something is maintained, the engine knows its applicability needs tracking.

If something is event-activated, the engine knows it belongs in an Event subscription index.

If something has a conditional lifetime, the engine knows which dependencies can invalidate it.

**We gain enormous opportunities for optimization when the engine understands what a definition means.**

That was one of the original goals of this project.

## 4. What I would want the authoring API to look like

I would like to be able to define the game's timing vocabulary once.

The following is proposed API design, beyond what is currently implemented.

```lua
local S = require("strata")
local T = S.Timing
```

### Action

```lua
Quali.Action = T.define {
    activation = T.Requested,

    allowance = {
        T.HasPriority,
        T.During(Quali.Main),
        T.EmptyStack,
        T.ActiveController,
    },

    execution = T.Queued,
    interruption = T.Open,
}
```

### Swift

```lua
Quali.Swift = T.define {
    activation = T.Requested,

    allowance = {
        T.HasPriority,
    },

    execution = T.Queued,
    interruption = T.Open,
}
```

### Trigger

```lua
Quali.Trigger = T.define {
    activation = T.Event,
    allowance = T.Automatic,

    execution = T.Queued,
    interruption = T.Open,

    ordering = T.ControllerOrder,
}
```

### Immediate

```lua
Quali.Immediate = T.define {
    activation = T.Event,
    allowance = T.Automatic,

    execution = T.Immediate,
    interruption = T.Exclusive,

    ordering = T.ControllerOrder,
}
```

### Continuous

```lua
Quali.Continuous = T.define {
    activation = T.State,

    execution = T.Maintained,

    lifetime = T.WhileApplicable,
}
```

### Replacement

```lua
Quali.Replacement = T.define {
    activation = T.Proposal,

    execution = T.Transform,

    ordering = T.AffectedController,
    repetition = T.OncePerProposal,
}
```

Now the person authoring the actual card doesn't need to understand any of that.

```lua
Ability {
    name = "Retaliation",

    timing = Quali.Trigger,

    on = Damage {
        target = Self,
    },

    effect = Damage {
        target = Event.Source,
        amount = Event.Amount,
    },
}
```

Or alternatively:

```lua
Ability {
    name = "Retaliation",

    timing = Quali.Immediate,

    on = Damage {
        target = Self,
    },

    effect = Damage {
        target = Event.Source,
        amount = Event.Amount,
    },
}
```

Changing a single reference changes the underlying performance characteristics of the Ability.

The engine understands how to handle everything that follows from that decision.

## 5. Priority is another excellent example

Currently, quite a lot of our priority handling is authored in the Quali overlay.

I'm increasingly convinced that the general priority machinery belongs inside Strata.

The general concept of priority includes:

- Eligible participants.
- Current authority.
- Transfer of authority.
- Passing.
- Consecutive passes.
- Resetting passes upon intervention.
- Opening response windows.
- Closing response windows.
- Suspending an existing window.
- Restoring a previous window.
- Nested windows.
- Exclusive execution.
- Determining when accumulated work may resolve.

Quali should be responsible for specifying **how priority behaves in Quali**.

For instance:

```lua
Quali.Priority = S.Priority.define {
    participants = Players,

    order = TurnOrder,

    afterDeclaration = NextController,
    afterResolution = PreviousOpponent,

    passCondition = S.AllPassed,

    resolve = S.Top,

    resetOnDeclaration = true,
}
```

Another game might resolve the entire queue after all participants pass.

Another might alternate priority between teams.

Another might allow only the targeted player to respond.

Another might have no priority outside combat.

These are different policies operating over essentially the same machinery.

## 6. Settlement deserves exactly the same treatment

This might actually be the largest architectural implication of what you're saying.

There is a fundamental interaction loop that should belong to Strata.

```mermaid
flowchart TD
    A[Interaction Proposed]
    B[Establish Authority and Allowance]
    C[Evaluate Interventions]
    D[Commit Interaction]
    E[Execute Effect]
    F[Publish Occurrences]
    G[Evaluate Mandatory Consequences]
    H[Stabilize State]
    I[Collect Earned Abilities]
    J[Process Mandatory Work]
    K[Admit Scheduled Work]
    L[Establish Priority]
    M[Await Input]

    A --> B
    B -->|Illegal| Reject[Return Rejection]
    B -->|Legal| C
    C -->|Modified| C
    C --> D
    D --> E
    E --> F
    F --> G
    G --> H
    H -->|Further consequences| G
    H --> I
    I --> J
    J -->|New interactions| E
    J --> K
    K --> L
    L --> M
    M --> A
```

The game should supply declarations for the different stages and their relative ordering. It should be possible to configure a different settlement order when a game's rules require one.

For example, Quali could define mortality as a mandatory consequence.

```lua
Quali.Mortality = S.Consequence {
    subject = Permanent,

    when = HP <= 0,

    treatment = {
        Champion   = Defeat,
        Summon     = Die,
        Alteration = Destroy,
    },
}
```

The engine already understands what it means to:

- Evaluate a mandatory consequence.
- Identify affected subjects.
- Accumulate simultaneous consequences.
- Process them.
- Reevaluate affected dependencies.
- Determine whether stability has been reached.
- Prevent ordinary priority from being offered prematurely.

That last list describes where I want the native system to end up. We have implemented portions of it, particularly bounded stabilization and grouped publication, but the complete orchestration still needs to be formalized.

## 7. The architecture I now think we should be pursuing

```mermaid
flowchart BT
    subgraph Core["Strata Native Core"]
        State[State and Identity]
        Index[Indexes and Dependencies]
        History[Journal and Provenance]
        Execution[Execution and Transactions]
        Query[Queries and Projection]
    end

    subgraph Mechanics["Strata Native Interaction Systems"]
        Timing[Timing]
        Priority[Priority]
        Ability[Ability Runtime]
        Events[Event Dispatch]
        Replacement[Intervention and Replacement]
        Settlement[Settlement]
        Lifetime[Lifetime and Maintenance]
        Work[Pending Work and Continuations]
    end

    subgraph Standard["Strata Standard Library"]
        Zones[Zones]
        Grid[Space and Grid]
        Clock[Clock]
        Relations[Relationships]
        Templates[Timing and Rule Templates]
    end

    subgraph Game["Quali Rulebook"]
        Definitions[Game Concepts]
        Policies[Timing and Priority Policies]
        Rules[Gameplay Rules]
        Treatments[Consequence Treatments]
    end

    subgraph Content["Quali Content"]
        Cards[Cards and Abilities]
    end

    Core --> Mechanics
    Mechanics --> Standard
    Standard --> Game
    Game --> Content
```

The middle section is what I think we've been underestimating.

We've invested heavily in the bottom section. We've also been quite productive in proving that we can build the upper sections.

But that middle section needs to become a deliberately designed engine subsystem in its own right.

## 8. Where we actually stand against that architecture

| System | Current implementation | Desired ownership |
|---|---|---|
| State and identity | 🟢 Native | Native |
| Journaling and provenance | 🟢 Native | Native |
| Indexed queries | 🟢 Native | Native |
| Transactions and rollback | 🟢 Native | Native |
| Suspended decisions | 🟢 Native | Native |
| Pending work | 🟢 Native | Native |
| Event publication | 🟢 Native | Native |
| Ability execution | 🟢 Native | Native |
| Ability timing classification | 🟡 Overlay | Native declarations |
| Priority management | 🟡 Overlay | Native configurable system |
| Trigger capture and admission | 🟡 Mixed | Native configurable system |
| Immediate resolution | 🟡 Mixed | Native configurable system |
| Replacement arbitration | 🟡 Standard library and overlay | Native configurable system |
| Continuous applicability | 🟡 Mixed | Native configurable system |
| Dependency invalidation | 🟡 Partial | Native |
| Settlement orchestration | 🟡 Mixed | Native configurable system |
| Consequence treatment | 🟡 Overlay | Native machinery, game policy |
| Game-specific terminology | 🟢 Overlay | Overlay |
| Card definitions | 🟢 Overlay | Overlay |

One important distinction is that much of the machinery currently authored through Lua is already compiled and executed natively. The remaining architectural issue is **who understands and owns its semantics**. A native interpreter executing a Lua-authored priority algorithm still requires every application author to understand and construct that algorithm.

You're asking us to eliminate that burden.

I agree.

## 9. The principle I would adopt going forward

Whenever we're deciding whether something belongs inside Strata, I would ask three questions.

1. **Does this concept have a stable meaning across games in our intended domain?**
2. **Does understanding this concept allow the engine to provide automatic behavior, enforcement, tracking, or optimization?**
3. **Would leaving it entirely to the application require every game author to reconstruct essentially the same machinery?**

If all three answers are yes, there is a very strong argument for making it a fundamental engine system.

Timing, priority, lifetime, replacement arbitration, and settlement all pass that test.

And I think that brings us much closer to what we originally intended Strata to be.

**Strata should understand what it means for an Ability to exist, become eligible, be activated, intervene, resolve, persist, and expire.**

Quali should tell it what those Abilities are, what circumstances permit them to operate, and what they actually do.

# II. The mechanics library

Yes. I think the distinction you're making is important, and it actually resolves a tension I've been having with the architecture.

**We should preserve the purity of the fundamental engine while building a substantial first-class mechanics library on top of it.** Both should be part of Strata. Both should be accessible through the public API. Both should benefit from native execution, indexing, journaling, and validation.

There is no reason that everything Strata provides has to exist at the same level of abstraction.

In fact, that's rather aptly what we named the project.

## The strata of Strata

I would separate the architecture into four principal levels.

| Layer | Responsibility | Examples |
|---|---|---|
| **0 — Kernel** | Irreducible computational fundamentals | Identity, state, operations, queries, transactions, history, dependencies |
| **1 — Mechanics** | Evergreen systems common to this family of games | Abilities, payments, priority, timing, replacement, settlement, lifetime |
| **2 — Structures** | Reusable organizational and gameplay structures | Zones, grids, clocks, decks, relationships, inventories |
| **3 — Game** | The particular definitions and rules of the game | Quali, Champions, Aura, Summons, Move, Damage, Flight |
| **4 — Content** | Individual expressions of the game | Alta, Qureen, individual cards and their Abilities |

The first three are all Strata.

```mermaid
flowchart BT
    subgraph Strata
        subgraph Kernel
            Identity
            State
            Transactions
            Queries
            Journal
            Dependencies
        end

        subgraph Mechanics
            Abilities
            Payment
            Timing
            Priority
            Settlement
            Replacement
            Lifetime
        end

        subgraph Structures
            Zone
            Grid
            Clock
            Inventory
            Relationships
        end

        API[Public Authoring and Interaction API]

        Kernel --> Mechanics
        Kernel --> Structures
        Mechanics --> Structures
        Kernel --> API
        Mechanics --> API
        Structures --> API
    end

    API --> Quali[Quali Rulebook]
    API --> Other[Other Game Rulebooks]
    Quali --> Cards[Card Corpus]
```

Every layer remains independently useful. A game can use Strata's payment system without using its grid system. It can use its event system without using conventional priority. It can author a completely different interaction model using the underlying kernel if necessary.

That flexibility is worth preserving.

---

# Payment is an excellent example

Let's look at what payment fundamentally means.

A payment is a requirement to satisfy some obligation through the expenditure, transformation, surrender, or commitment of something.

The thing being paid doesn't particularly matter to the underlying system.

| Payment | Underlying operation |
|---|---|
| Spend 3 Mana | Decrement a resource |
| Spend 20 Aura | Decrement a resource |
| Pay 5 HP | Reduce a property under a payment rule |
| Discard a Card | Transfer an entity between collections |
| Sacrifice a Permanent | Perform an authorized lifecycle transition |
| Exert a Champion | Change a state |
| Remove 3 counters | Consume associated quantities |
| Reveal a Card | Satisfy an information obligation |
| Return a Summon | Perform a relocation |
| Forgo your next draw | Establish a future obligation |

Clearly, the engine shouldn't have to understand what a Summon or Aura is to understand a payment.

But there is an enormous amount of functionality that is universally expected of payments.

### What the payment system should own

| Capability | Responsibility |
|---|---|
| Requirement | Define what must be satisfied |
| Affordability | Determine whether payment is possible |
| Selection | Identify eligible payment subjects |
| Alternatives | Allow one of several payment methods |
| Composition | Require multiple payments together |
| Quantity | Fixed, variable or calculated payment |
| Modification | Increase, reduce, substitute or waive costs |
| Reservation | Prevent incompatible reuse during planning |
| Authorization | Determine who can spend what |
| Commitment | Establish the point of expenditure |
| Atomicity | Prevent incomplete payment transactions |
| Attribution | Record who supplied each payment |
| Receipt | Preserve exactly what was paid |
| Reversal | Support authorized compensation |
| History | Make previous payments queryable |
| Projection | Calculate viable payment options without spending |

That is a legitimate engine subsystem.

Imagine how much code Quali would have to implement independently if we left all of that to the application.

And then imagine making another game with Strata and having to do it again.

## What that API might look like

These are proposed declarations illustrating the design.

The game defines its payment instruments.

```lua
Quali.Aura = Payment.Resource {
    subject = Controller.Champion,
    property = Aura,
    operation = SpendAura,
}

Quali.Discard = Payment.Selection {
    candidates = Controller.Thoughts,
    operation = Discard,
}

Quali.Sacrifice = Payment.Selection {
    candidates = Controlled.Permanents,
    operation = Sacrifice,
}

Quali.Exert = Payment.Operation {
    subject = Self,
    operation = Exert,
}
```

Then, when authoring an Ability:

```lua
Ability {
    timing = Swift,

    cost = Aura(20),

    effect = Damage(Target.Enemy, 5),
}
```

Or:

```lua
Ability {
    timing = Action,

    cost = Payment.All {
        Aura(20),
        Exert(Self),
        Discard(1),
    },

    effect = Draw(3),
}
```

Or:

```lua
Ability {
    timing = Swift,

    cost = Payment.Any {
        Aura(30),
        Sacrifice(1),
    },

    effect = Heal(Self, 10),
}
```

Or something more interesting:

```lua
Ability {
    timing = Action,

    cost = Payment.Variable {
        name = "X",
        instrument = Aura,
        minimum = 1,
    },

    effect = Damage(Target.Enemy, Payment.X),
}
```

The application doesn't need to manually implement affordability, choice suspension, expenditure tracking, rollback, or receipt construction for any of those combinations.

The mechanics layer handles that.

The game supplies the rules governing what spending Aura, exerting, and sacrificing actually mean.

## And consider the implications for arbitrary Ability authoring

This is where it becomes particularly valuable to us.

If payment is a first-class engine concept, then other Abilities can interact with payment as a concept.

```lua
Continuous {
    modify = Payment.Cost,

    where = {
        controller = Self.Controller,
        ability = Attack,
    },

    adjustment = Reduce(5),
}
```

```lua
Trigger {
    on = Payment.Completed {
        instrument = Sacrifice,
    },

    effect = Draw(1),
}
```

```lua
Replacement {
    on = Payment.Proposed {
        instrument = Aura,
    },

    replace = Payment.With(HP),
}
```

```lua
Ability {
    timing = Swift,

    effect = Payment.Refund(
        History.LastPayment(Self)
    ),
}
```

That last one goes directly back to one of the examples you gave at the beginning of this project.

**ReversePreviousPayment.**

If we have a mature payment system, we don't have to reconstruct what happened by searching through miscellaneous property changes, zone transfers, and historical operations.

We have an addressable payment occurrence containing its constituent operations, provenance, actual expenditures and receipt.

The game still determines whether a particular payment can be reversed and what restitution is legally possible.

The engine already knows what the payment was.

---

# What other evergreen systems should we consider?

I think we should undertake an explicit inventory of these before continuing too far into the Quali implementation.

Here is my preliminary classification.

## A. Interaction mechanics

| System | First-class capabilities |
|---|---|
| **Ability** | Definition, membership, activation, occurrence, execution |
| **Action** | Proposal, authorization, execution, consequences |
| **Effect** | Application, composition, modification, results |
| **Timing** | Activation conditions, scheduling, allowance |
| **Priority** | Authority, passing, response windows, accumulation |
| **Resolution** | Execution ordering, interruption, continuation |
| **Settlement** | Mandatory processing, stabilization, completion |
| **Chain** | Semantic grouping, causal identity, atomic boundaries |
| **Payment** | Affordability, composition, expenditure, receipts |
| **Permission** | Grants, prohibitions, exceptions, consumption |
| **Replacement** | Intervention, substitution, arbitration |
| **Prevention** | Suppression, reduction, consumption |
| **Modification** | Persistent and temporary transformations |
| **Trigger** | Subscription, matching, capture, admission |
| **Obligation** | Future requirements and deferred performance |

## B. State and relationship mechanics

| System | First-class capabilities |
|---|---|
| **Resource** | Quantities, availability, limits, expenditure |
| **Counter** | Typed associated quantities |
| **Status** | Applicability, stacking, suppression, duration |
| **Lifetime** | Expiration, conditional existence, source dependence |
| **Ownership** | Persistent attribution |
| **Control** | Current authority and temporary reassignment |
| **Attachment** | Host relationships and dependent lifecycles |
| **Membership** | Granting, removing, inheriting and copying |
| **Identity** | Persistent identity versus instance or presence |
| **Creation** | Instantiation from definitions and templates |
| **Copy** | Selective duplication of properties and behavior |
| **Transformation** | Changing an object's effective definition |

## C. Selection and information mechanics

| System | First-class capabilities |
|---|---|
| **Targeting** | Eligibility, commitment, revalidation |
| **Choice** | Mandatory, optional, bounded and conditional decisions |
| **Selection** | Candidate sets, quantities, uniqueness, ordering |
| **Allocation** | Distribute quantities across subjects |
| **Search** | Filter and select from eligible collections |
| **Randomization** | Deterministic sampling, ordering, replay |
| **Visibility** | Public, private and selectively available information |
| **Projection** | Legal actions, available options, predicted consequences |
| **Validation** | Rejection reasons and dependency-aware invalidation |

## D. Structural mechanics

| System | First-class capabilities |
|---|---|
| **Zone** | Membership, transfers, entry, departure |
| **Collection** | Ordered and unordered entity groups |
| **Space** | Location, topology, distance and adjacency |
| **Grid** | Coordinates, occupancy and traversal |
| **Clock** | Boundaries, intervals, recurrence and progression |
| **Turn** | Participants, sequence, advancement and interruption |
| **Inventory** | Containment, capacity, equipment |
| **Deck** | Ordered access, draw, insertion, shuffle |
| **Participant** | Agency, ownership, control and eligibility |

This is a candidate inventory. Some of these will turn out to be different expressions of the same underlying mechanism. Others may justify dedicated native support.

We should establish that through implementation and behavioral testing.

---

# Something else I think is particularly important

We shouldn't automatically assume that every first-class system needs to be implemented as a separate hardcoded C++ subsystem.

There are three legitimate implementation strategies.

| Implementation | Appropriate use |
|---|---|
| **Native kernel primitive** | Fundamental operations requiring direct state, transactional or indexing authority |
| **Native mechanics subsystem** | Complex, widely reusable behavior with specialized execution or performance requirements |
| **Standard library declaration** | Reusable mechanics that can compile efficiently into existing native operations |

From the perspective of someone authoring a game, all three should have equally dignified, documented APIs.

For example, if a payment declaration can compile into existing transactional operations with no runtime Lua involvement, excellent. If efficient payment planning requires a specialized native solver, we can introduce one without changing the game author's understanding of payment.

The authoring contract should remain stable.

## Where I think we need to be particularly disciplined

A first-class mechanic should generally provide four things together.

| Surface | Example using payment |
|---|---|
| **Authoring** | Define an Ability's cost |
| **Interaction** | Select and submit a payment |
| **Query** | Determine affordability and available alternatives |
| **Evidence** | Inspect the resulting payment and its contributions |

I would actually add a fifth for Strata specifically.

| Surface | Example |
|---|---|
| **Intervention** | Modify, replace, redirect, prohibit or respond to a payment |

Because this is the kind of engine we're building.

It's insufficient to make a convenient mechanism for paying costs if another Ability cannot intelligently interact with that mechanism.

The same principle applies to movement, targeting, ownership, drawing, activation, resolution, and every other major mechanic.

---

# My recommendation

I would preserve the kernel we've been building and formally establish a **Strata Mechanics Library** as a distinct architectural responsibility.

It's the layer that makes the engine exceptionally convenient for developing games in this domain while retaining the expressive power of the underlying system.

I would begin with these five families, in this order:

1. **Ability lifecycle and timing** — establish the common representation of how interactions become active, eligible, committed and resolved.
2. **Priority and resolution** — establish configurable accumulation, response and execution behavior.
3. **Payment and commitment** — establish composable costs, affordability, expenditure and receipts.
4. **Intervention and modification** — establish replacement, prevention, permission and continuous modification.
5. **Settlement and treatment** — establish mandatory consequences, stabilization, expiration and termination policies.

We already have meaningful implementations of portions of all five. The job would be to identify their shared underlying responsibilities, consolidate them under the appropriate Strata owners, and have the Quali overlay consume those systems through their public declarations.

**I don't think this represents a change in the original objective at all.** I think it's a refinement of what we mean by a universal engine.

We want somebody building a new game with Strata to spend their time defining what their game does, with an extensive vocabulary of reliable, interoperable mechanics already available to them.

---

# III. Expressive completeness and composability

**Strata should be functionally complete within a deliberately established problem domain.** Quali defines the game. Strata supplies the logical capabilities necessary to express and enforce its rules. As the game's vocabulary grows, changes to Strata should become increasingly exceptional.

> **What is the irreducible logical capability that makes this behavior possible, and can Strata already express it without acquiring any knowledge of the game that requires it?**

Ask this before adding a primitive, a subsystem, a special handler or a second path through an existing mechanic. Describe the behavior without naming the Card that exposed it. Try to express it through the public API first.

## 1. Decide who owns the change

| New requirement | Expected owner |
| --- | --- |
| A Card or Ability combining existing concepts | Content declares the combination. |
| A keyword, resource, mortality rule or ordering policy | The game rulebook defines its meaning and limits. |
| A recurring pattern of valid declarations | The authoring library packages the existing operations. |
| A form of interaction that cannot be expressed | Strata mechanics supplies a reusable contract. |
| A missing guarantee of identity, authority or atomicity | The kernel enforces the guarantee for every caller. |

**Strata should make the correct implementation the easiest implementation.** A short declaration should carry the same validation, execution, history and intervention opportunities as the longer form it replaces.

## 2. Require closure under composition

A new Trigger should be able to invoke every compatible effect. A new effect should work with existing selectors, schedulers and interventions. A new relationship should be usable in conditions, queries and targeting wherever its domain permits.

A restriction needs an explicit reason. Check type, authority, timing, lifetime, information access and game policy. If the only explanation is that nobody has implemented this pairing yet, record a gap in the contract.

---

## 3. Preserve meaning through every API surface

Composition applies to all five surfaces. Consider a rulebook that permits Sacrifice as payment. The same Sacrifice must remain identifiable when another operation requests it. The enclosing Payment adds an obligation, a payer and a reason.

| Surface | What a composed mechanic must support |
| --- | --- |
| Authoring | Designate the ordinary operation as a cost and declare what satisfies the obligation. |
| Interaction | Select a legal subject once. Preserve the chooser, authority and commitment boundary. |
| Query | Explain affordability and eligible choices without spending a resource or consuming a reaction. |
| Evidence | Find the Sacrifice, the Payment it served, the Ability and the payer. |
| Intervention | Apply permitted prevention or replacement. Let the rulebook decide whether the result satisfies the cost. |

A listener may care about every Sacrifice, only those made as payment, or only those made on another participant's behalf. Answer each question from the recorded relationships. A change of Zone alone cannot establish why the object moved.

## 4. Keep the whole chain and its parts addressable

An Attack can cause Damage, which causes Life Loss, which changes HP. Paying HP might produce the same numerical change. Preserve the requested operation, authorization, proposal, intervention, performed operation, state change and earned consequences wherever those stages occur.

A player may see a single Ability while the engine records many operations. Give the chain a stable identity and preserve each constituent's own scope, cause, result and disposition. The game declares which boundaries permit observation, interruption and settlement.

For example, an Ability might refund half the Aura spent on an Attack the first time an opponent prevents its Damage each round. Follow the prevention back to the proposal, Attack and payment receipt. The prevention rule needs no knowledge of Aura or the refund.

**A useful counterexample.** Append two independently authored fragments that each call their first result _result1. Prevent the first Damage and allow the second. Each fragment must branch on its own result. Copy the edited Ability, change one target and suspend it. After restoration, verify both branches, the copy's parent and the original's unchanged inputs. The final HP total alone cannot prove any of this.

---

## 5. Declare when a value is determined

“Deal Damage equal to the target's HP” leaves a decision to the author. A target has 8 HP when selected, 5 when the Ability resolves and 3 immediately before the Damage operation. Each amount can be correct under a different rule.

| Policy | Question the declaration must answer |
| --- | --- |
| Live | At which execution step is the current value read? |
| Captured | Which occurrence freezes the value, and who retains it? |
| Historical | Which identity and point in recorded history supply the value? |
| Derived | Which applicable dependencies determine the result? |
| Committed | Which accepted decision or expenditure must survive later changes? |
| Revalidated | Which condition must still hold, and what happens if it fails? |

These choices can coexist. An Ability may preserve its paid amount, revalidate a captured target and read that target's live resistance. Specify what a copy inherits, what it recomputes and what happens if the source leaves. Expose the relevant timing in the declaration and the evidence.

## 6. Separate observation, settlement and admission

Suppose one operation deals lethal Damage to every Permanent, including a listener that reacts to Damage suffered by others. Waiting until after removal to look for listeners can erase a reaction that was already earned.

| Stage | Responsibility |
| --- | --- |
| Observe and capture | Publish the occurrence. Record qualifying reactions with their source, controller, cause and required values. |
| Reach the boundary | Finish the designated group. Intermediate facts may be observable before treatment is due. |
| Stabilize | Classify mandatory consequences together where required. Apply treatment and recheck affected dependencies until stable. |
| Decide and admit | Apply survival policy, obtain choices at the declared time and admit eligible work in the required order. |
| Return priority | Recheck consequences created by admission. Resume only when the game permits it. |

Test both policies for a departed source. One game may retain the earning and another may invalidate it. Preserve the cause and disposition in both cases. Bound repeated work and report failure if stabilization cannot finish.

---

## 7. Require evidence before extending Strata

Start with the smallest reproducible case. Trace the existing declarations and their actual effects. Identify the first point at which the public contract loses information or cannot enforce the requested behavior.

| Finding | Engineering response |
| --- | --- |
| The behavior already works | Use the existing path and add the unfamiliar case to its tests. |
| The declaration is unnecessarily difficult | Improve the authoring surface over the same execution path. |
| The declaration is correct but too expensive | Measure the workload. Optimize lookup or execution behind the contract and verify identical outcomes. |
| The implementation breaks its contract | Repair the responsible owner and test the affected callers. |
| A necessary distinction cannot be expressed | Name the missing guarantee, its narrowest owner and another independent use it enables. |

Before merging a new mechanism, explain which paths it replaces and how it affects existing definitions, pending decisions, saved games, history and deterministic replay. Retire superseded paths. Preserve differences that have a rule or authority requirement.

## 8. Prove maturity with unfamiliar combinations

**A feature should be considered mature when it has demonstrated usefulness beyond the example that motivated its implementation.** Apply this standard to each of the five families in Chapter II, in the same implementation order.

Exercise the mechanic alone, in a game-independent rulebook and in Quali. Then freeze the public contract and try a combination chosen independently of its implementation. For example, transfer an unpaid obligation while another reaction competes for the same entitlement. Remove the source during a decision and restore the saved game.

Check legal projections and rejected inputs, competing interventions, interruption, historical explanation, bounded settlement and replay. Compare with headless Quali where it supplies a reference. Record any intentional policy difference.

**Measure the cost of extending the game.** For each batch, report the attempted combinations, which worked through existing declarations, which needed rulebook or engine changes, and which remain unexplained. Record duplicate paths retired and any Card-specific handlers introduced. Track execution speed separately. Loading 50,000 definitions measures throughput. Expressing unfamiliar behavior through an unchanged contract measures architectural progress.

## 9. Require semantic introspection of public declarations

**Define a concept once.** Independent tools should be able to inspect the same public declaration that authors use and the game enforces. A tool should be able to discover what the concept represents and how to combine it with other concepts without reading private implementation code or maintaining a parallel rulebook.

Expose the following information wherever it applies.

| Question | What the declaration should tell a consumer |
| --- | --- |
| What can I supply? | Named inputs, value types, concept and relationship requirements, and constraints on legal values. |
| Who supplies it? | Required, optional, defaulted, derived or contextual inputs, including the authority that chooses each value. |
| What becomes available? | Results, possible occurrences, their fields and their relationship to the operation that produced them. |
| Where can I use it? | Scope, lifetime, evaluation time, visibility and the conditions for composing with another operation. |

Separate static guarantees from decisions that depend on the match. Point consumers to the existing authorized query or validation path for dynamic requirements. Preserve unknowns explicitly. A missing description grants no permission and exposes no private state.

Preserve existing authoring calls and behavior as descriptions become richer. Derive descriptions from the declarations that drive validation and execution. Keep game terminology, grammar and contextual conventions with the game. A tool may offer another way to express an Ability. The resulting declaration must pass through ordinary admission and retain the same execution, history and intervention opportunities.

Test this with an unfamiliar game. Change a public requirement once and verify that independent tools and runtime enforcement agree. Check existing authors, incomplete descriptions, denied access and ambiguous input. Record any rule a consumer still has to duplicate.

# IV. Ownership throughout the lifetime of a concept

**When Strata assumes ownership of a concept, it assumes responsibility for making that concept comprehensively observable, queryable, and composable throughout its lifetime, including its retained history.**

## Ask one question at the appropriate time

An author should start with a familiar subject, follow a relationship and add a condition. Time is a condition too. “Current enemies who attacked last turn” and “units who were enemies when they attacked” share a history. They evaluate the relationship at different moments.

Keep the identity of a definition, a physical object, a visit, an invocation and each resulting occurrence distinct wherever the rules can tell them apart. Preserve the connections between them. A whole action must remain addressable alongside its parts, including the reasons for any difference between what was requested, permitted and applied.

## Keep one authority for each answer

Derive inspection, filtering, selection, preview, validation and execution from the same declaration and evidence. A game defines what counts as an enemy or a qualifying hit. Strata supplies the means to find it. A client should never need its own ledger of facts that Strata already retains.

Expose only what each audience may know. Distinguish a negative result from unavailable evidence, a stale reference or a pending decision wherever the caller may learn the distinction. A query grants no authority to act. It must neither consume a permission nor advance play.

## Require proof before declaring an owner complete

For each owner examine declaration, execution, inspection, selection, relationships, historical access, intervention, projection, lifetime, attribution, composition and cost. Record the accessible contract, an independent use, a failing example or untested boundary, and a reason for every exclusion.

Change a relevant input during a pause. Test rejection, restoration and replay. Check an unrelated change too. Show that the correct results are retained or invalidated and measure work against the relevant population. Document ordering, retention, limits and the cost of cold and repeated queries.

Exercise the public contract with an unfamiliar ability and a second consumer. Classify missing evidence, missing access, inconvenient authoring, game policy and performance separately. Extend the narrowest existing owner that can supply the guarantee.
