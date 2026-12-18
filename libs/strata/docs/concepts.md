# How a match works

[Documentation](README.md) / Core concepts · [First command](start.md) · [Rulebook authoring →](rulebook.md)

The same command can be legal in one match and unavailable in another. The **rulebook** defines what players can do and under which conditions. Each **session** tracks the pieces, values, pending decisions and history of one match. A **player view** shows the information and actions available to one participant in that session.

## The vocabulary of a rulebook

A rulebook gives a game its vocabulary. Strata provides the mechanisms for defining and using it. The examples here come from a [small board game](../../../examples/strata/rulebook/game.lua).

| Term | What it means | Example from the board game |
| --- | --- | --- |
| **Concept** | A named test of whether one entity qualifies. | Is this piece a `Combatant`? |
| **Relation** | A named test involving two entities in specific roles. | Is this piece an `Enemy` of this player? |
| **Command** | An operation the host can submit during ordinary play. | `Step` requests movement using the player’s turn allowance. |
| **Action** | A command or procedure marked as a distinct unit of gameplay so other rules can identify the work it performs. | `Move` checks the destination, changes the position and announces the result. |
| **Ability** | An authored behavior that can call the queries and procedures the rulebook exports. | `Advance` requests the same `Move` action without spending the turn allowance. |
| **Event** | A particular occurrence in a match’s history. | One occurrence of the `Moved` fact identifies the piece, origin and destination for that action. |

A concept can build on another concept. In this example a combatant must first qualify as a permanent, then satisfy a mobility test. A relation can use concepts to restrict both participants. The game checks that the origin is a player and the subject is a permanent before it considers whether the player controls that subject.

The [standard rulebook builders](rulebook.md#define-the-rules-once) compile concepts and relations into boolean queries. They read the current state each time you ask. If a piece changes hands, you can ask whether it still qualifies as an enemy without maintaining a second list of enemies.

## From declarations to play

| Boundary | Responsibility |
| --- | --- |
| Setup | The author defines fields, starting entities, operations and rules. Strata checks and compiles them. |
| Input | The host selects a session, actor and expected revision. |
| Execution | Strata evaluates the game rules, pauses if necessary and records accepted changes. |
| Presentation | The trusted host selects fields, descriptions and available actions for each player. |

Lua builder calls run at setup. A builder such as `a.add(a.get(player, "score"), 1)` describes work for the native runtime. Use `a.when` for a condition that depends on the live match. Use ordinary Lua control flow to generate different declarations for different game configurations.

## Choose an operation

Strata defines the operation kinds. The last column illustrates possible uses, with names chosen by the authors of individual games.

| If you need to… | Declare | Example |
| --- | --- | --- |
| Read a value without changing play | Query | Read the acting player’s score. |
| Accept an input during ordinary play | Command | Request a move to a destination. |
| Allow a specific input while a choice is open | Interrupt | [Transfer control of a pending choice](../tests/features/player/prompts/interrupt.lua). |
| Share a trusted step across rules | Procedure | [Transfer credits](../../../examples/strata/exchange.lua) for either payment or a refund. |
| Announce something that happened | Fact | Record the unit, origin and destination of a move. |
| Let content compose a game's approved calls | Ability | [Advance](../../../examples/strata/rulebook/expansion.lua) requests the game’s `Move` action. |

A **rule** attaches to an operation. A before rule can change the proposed arguments. An after rule can react to the outcome. Facts accept after rules. Queries have no attached rules. [The encounter](../../../examples/strata/encounter/game.lua) redirects damage before application and remembers the actual loss afterward.

A game can expose a query or procedure to Ability authors with `D.export`. Player visibility is a separate decision. The trusted host still decides which commands to offer and which results to reveal. Loading Lua source is a trusted setup step. The compiler's restrictions apply to the resulting Ability program.

## What commits together?

Each accepted submission or answer advances one revision. The input can run many operations or pause in the middle of one. A rejection rolls back that input's changes. Earlier accepted costs, choices and facts remain in the session.

For example, if a rule spends a coin and then asks for a destination, a saved prompt already includes the spent coin. An invalid answer leaves the coin spent and the prompt open. A designer who wants a refund must define when and how it occurs. See [settling a delayed cost](../tests/features/payment/settlement/commitment.lua).

A **batch** groups related writes within an input. This matters when an item must be in exactly one place. Declare all participating locations in an exclusion group and mark which subjects require a location. Transfer in one batch so the engine can check the final set of claims. A separate team or attachment relationship can coexist with location. See [membership fields](api.md#membership-fields).

## Choose a wait policy

- **A choice is guaranteed to exist.** Use `a.choose` with live references. An empty pool rejects the input. The offered references must remain live while the choice is open.
- **The set may change.** Use the [standard choice builder](../lua/standard/selection.lua) with an `unavailable` body. It captures an identity, rechecks eligibility on answer and invokes the designated fallback if needed. The [commitment example](../tests/features/payment/settlement/commitment.lua) covers retirement and changed control.
- **A required effect may become impossible.** Check availability before changing that action's state. Within a void Ability, `a.require_available` can end the effect and let its caller settle it. Earlier writes can still commit. See [failure reporting](decisions.md#trusted-diagnostics).

A paused computation needs an answer. **Queued work** waits for a rule to resolve, redirect or cancel it. A game can use both, such as placing an effect on a stack and then pausing to collect its targets. The rulebook determines the order and who may respond.

## Keep identifiers separate

| Value | What it identifies | How to use it |
| --- | --- | --- |
| `ref` | A live entity | Read or update its fields. Retirement ends live access. |
| `id` | A persistent entity identity | Check `a.exists` before recovering a live reference with `a.recover`. |
| Revision | An accepted input count on a branch | Reject stale submissions. |
| Journal position | One row of execution history | Read with `s:entry(position)`. Many rows can share a revision. |
| `event` | A particular occurrence in that history | Follow the occurrence with `s:context(event)` or convert it with `s:position(event)`. |
| Player reference or route | A visible object or offered input in one endpoint | Return the exact supplied value in the current [player message](players.md). |

A **fork** starts a separate session at the current state. A **checkpoint** stores state and suspended work for later restoration with the same catalog. A **replay** runs accepted inputs again. [Repeating an action](../../../examples/strata/README.md#repeat-an-action-with-trusted-rules) is new gameplay and applies today's rules to a new request.

**Next** · [Define an action and extend it with permissions](rulebook.md) or [look up a session method](lua.md).
