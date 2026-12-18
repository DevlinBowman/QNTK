# Architecture and interoperability

[QNTK](../README.md) · [Intent](../INTENT.md) · [Framework API](quickstart.md) · [Development](development.md)

## One declaration, one owner

An author declares something once. The owner preserves its meaning through the operations it supports. A caller should be able to follow a decision from the original declaration to an observable result without recreating the owner's reasoning. Sharing an implementation must preserve distinctions the author relies on.

For example, a screen can replace a list of destinations with a board. The board maps a pointer to an advertised choice. The same choice still goes through the same admission check. Two choices that occupy the same cell keep their distinct identities.

| Owner | What the author supplies | What the library maintains |
| --- | --- | --- |
| Strata | Concepts, actions, rules and disclosure policy | Legal execution, pending decisions, consequences, evidence and replay |
| Porta | Participants, controllers, room and connection policy | Bound clients, delivery, revisions, retries, handoff and rejoin |
| Forma | Components, styling, layout and gestures | Retained views, input, geometry, drawing and animation |
| Memoria | Record names, formats, codecs and grouping | Verified storage, publication, generation checks and recovery |
| QNTK | Game declaration, optional persistence and screen factory | Bind participants, coordinate saves and rollback, and connect the application lifecycle |
| Application | The game, public information, active seat, outcome and screen | Domain and product policy, including when to request a new game |

The [framework](../qntk/qntk.lua) coordinates independent local matches. Each match owns its session and bindings. The optional desktop adapter installs LÖVE callbacks only when explicitly run. A headless host can omit Forma. A tool can use Forma and Memoria with no rules engine. An application may substitute its own provider or storage backend through the existing contracts.

## Removing the façade

Run the [chess opening](../examples/chess/tests/standalone.lua) with only Strata and the game on the Lua path. Strata generates candidates, probes legality, projects history and selects the visible evidence for a revision. [Porta](../libs/porta/tests/run.lua) checks the identity and contents of issued choices against an independent provider. [Forma](../libs/forma/tests/features/input/actions.lua) operates a picker with plain items, a publication callback and synthetic input. Memoria runs its [storage checks](../libs/memoria/tests/run.sh) without a game engine.

When combined, QNTK binds the active Porta page to the screen and gives Forma the lifetime of that decision. It passes the submitting participant’s published view to Strata for evidence and coordinates publication with the Memoria checkpoint. If saving fails, it rebinds the prior Strata fork before the screen can act again.

## Review a composition

Use [Strata’s composition and ownership chapters](../libs/strata/engineering/goal/engine-design.md#iii-expressive-completeness-and-composability) as design criteria for every QNTK layer. The following questions guide development. See the [chess benchmark](chess-benchmark.md#promotion-as-a-composition-test) for current coverage and gaps.

Start with the author's vocabulary. In [Strata’s Giant Scorpion example](../libs/strata/engineering/goal/implementation-guide.md#3-giant-scorpion-is-the-reference-case), an ability uses an Attack with Seeking. Removing Seeking should change targeting even if the printed title stays the same. Another ability can reuse Seeking without inheriting the first ability's timing or cost.

Keep the definition, each use inside a parent, its binding to a particular instance and each invocation distinguishable. Preserve the order and number of uses, even when two uses supply identical arguments. Each can have its own result. Follow the owner's references between them. An input binding, a participant's permission and a recorded consequence have different lifetimes.

| Review question | What a change must preserve |
| --- | --- |
| How does an author combine parts? | Define named roles, types, defaults and constraints once. Bind each use by reference. A convenience should expose the same parts and allow individual overrides through the ordinary API. |
| How does a player act? | Resolve a device intent against a Forma target in the current scope. For a game choice, retain the exact option Porta issued to that participant. Strata rechecks legality at execution. |
| What can someone ask? | Derive inspection, eligibility and preview from the same declarations and authorized evidence. State when values are captured or rechecked. Keep queries free of gameplay effects. |
| What happened and why? | Connect the request to the decision and actual outcomes, including rejection or replacement. Preserve the relationships needed after recovery through the owner's retained evidence. Respect disclosure at every step. |
| What can change independently? | Let a developer replace a binding or presentation without touching the rule. Let a rule intervene on a permitted part while its parent determines how the result counts. |

Try a new combination of existing parts. If it fails, identify the constraint in type, authority, timing, lifetime, visibility or game policy. An unimplemented pairing is a gap. Fix the first boundary that lost the relationship before adding a special handler or a second record of the same fact.

## Stable identities

See [the identity contract](identity.md) for the owner and lifetime of every reference. QNTK binds the [same action intent](input.md) to the selected Forma visit and the current decision, then submits the original Porta choice. The identity of a rendered object and its current permission to act have separate lifetimes.

## Follow a decision

1. The game supplies a [Strata player surface](../libs/strata/docs/players.md). The host binds the actor. The endpoint determines which actions, answers and previews that viewer can receive.
2. The [Porta provider](../libs/porta/porta/providers/strata.lua) adapts that endpoint. [Porta](../libs/porta/README.md#make-a-decision) ties requests to a participant and retires obsolete decisions. Seat identity and the current actor can differ.
3. A [Forma control](../libs/porta/README.md#use-forma) presents a published choice. A [custom control](../libs/porta/tests/integration/forma/controls.lua) can use the same invocation. Drawing, hovering or skipping an animation cannot advance the match.
4. The provider validates the submission against the current authority. Use a fresh decision after a rejection or a handoff. An uncertain delivery follows [Porta's receipt recovery](../libs/porta/docs/hosting.md). Creating a new submission can repeat an action.

The host retains live pages, rule evidence and storage handles. Screens receive scoped operations and detached public data. An external game can supply [its own provider](../libs/porta/tests/support/provider.lua) without importing Strata.

## What survives an interruption?

| Situation | Owner and evidence | What to do |
| --- | --- | --- |
| An actor changes while a screen is open | [Porta notifications](../libs/porta/README.md#follow-changes) | Retire the old interaction and read the new view for the same participant. |
| A reply is lost while the host stays alive | [Porta attachment and receipt](../libs/porta/tests/features/hosting/recovery.lua) | Rejoin the same binding while permitted and resolve the outstanding request. |
| A client misses a projection update | [Porta projection checkpoint](../libs/porta/docs/hosting.md#private-projection-changes) | Refresh the private display baseline. It cannot recreate the match. |
| The host exits during a choice | [Strata checkpoint](../libs/strata/docs/lua.md) and [Memoria record](../libs/memoria/README.md#save-a-strata-session) | Load into a compatible fresh session. The local match binds fresh participants. Custom hosts own their replacement policy. |
| A write is interrupted | [Memoria recovery](../libs/memoria/README.md#what-happens-when-a-save-fails) | Read the most recent valid generation and handle any reported degradation. |
| A developer wants to reproduce a UI interaction | [Porta recording](../libs/porta/README.md#record-or-connect) | Play recorded exchanges in order. To reproduce authoritative outcomes, use Strata replay. |

A save can pass storage checks and still fail rulebook admission. Keep a working session until the replacement has passed both checks. Persist related records together when a partial update would violate an application invariant. The game determines what a purchase or reward means.

## Where to make a change

Start with a small example against existing public calls. If the problem concerns one library's guarantee, fix it there and add a focused test. Put shared lifecycle behavior in QNTK and game-specific policy in the application. Reuse the [optional Forma adapter](../libs/porta/porta/forma.lua) and [Strata checkpoint adapter](../libs/memoria/memoria/strata.lua) where they fit. An adapter should only load the libraries it connects when explicitly selected.

Before creating a common interface, test whether the operations actually have the same inputs, authority, lifetime and failure behavior. In particular, a rule revision, connection generation, mounted view and durable record generation all have different owners. They are unsafe substitutes for one another.
