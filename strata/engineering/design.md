# What belongs in Strata

> Historical references to external game files and commands use the original sandbox layout.

The [interaction guarantees and failure reporting specification](interaction-contracts.md) assigns responsibility for state constraints, stalled decisions, declaration timing and player visibility.

The design test is whether someone can introduce a behavior, let another author observe or alter it, and later explain what happened without editing the original behavior to support each new use. Omni supplied that question. The evidence here comes from running the [tests](../tests), including the prepared Quali catalog (`games/quali/legacy_import/import.lua`).

## One execution path

[Rule packages and Ability packages](../docs/rulebook.md) compile through the same catalog. Trusted rules own field access, publication and admission of public calls. Restricted Ability bodies can compose those calls. The native compiler enforces the boundary after Lua lowering. The Quali adapter generates restricted effect bodies and trusted orchestration for admission, targeting, timing and disposition.

```text
Prepared content + external rules + reusable declarations
                         |
                  C authoring API
                         |
               checked immutable catalog
                         |
player message -> bound viewer -> proposed input -> session
                                         |          |
                                    fork preview    |
                                         |          v
                                         +--> native execution
                                                    |
                                     accepted state + evidence
                                                    |
                                projected view / trusted inspection
```

| Owner | Responsibility |
| --- | --- |
| [Catalog](../src/catalog) | Check value types, names, argument contracts, scopes, effects and branches before play. |
| [Runtime](../src/runtime) | Own state, identities, ordered data, execution, suspension, history, transactions and deterministic random choices. |
| [Public contract](../include/strata.h) | Publish definitions and provide trusted session operations to foreign hosts. |
| [Reusable declarations](../lua/standard) | Build common spatial, membership, registration, repetition and historical copy patterns using the public vocabulary. |
| Game (`games/quali`) | Define all rule names, resources, timing, expiration, legal commands, projections and printed content interpretation. |
| [Host](../lua/viewer.lua) | Bind one actor, isolate previews, issue routes, check revisions and return detached responses. |

An author can introduce a new operation, compose queries, intercept proposed arguments or react to facts without changing C++. A new primitive needs a reason at the runtime boundary. For example, simultaneous writes require a common baseline and indivisible historical reads. The native batch supplies those guarantees. Which coordinates Switch changes belongs to the game.

## What is tracked automatically

An invocation begins with an actor, parent and original arguments. Before rules may amend the effective arguments. The body may call another operation, emit a fact, stage work or pause for a choice. The completion retains effective arguments and the result before after rules run. Rule entries mean evaluation, even when a condition skips its body.

State changes record entity, field and before/after values. A decrease in HP has many possible meanings. The game publishes the specific facts for Damage, Life Loss and HP payment. The runtime connects each fact to its cause. A rule can follow the parent chain to an enclosing operation or read a prior field value at a fact. Cross-references connect historical reads, copied work, resolution and repetition to earlier evidence.

Three forms of identity matter independently.

- A live reference can address a current entity. An identity can outlive retirement and identify a historical subject. Retired IDs are never recycled within a branch.
- A queued procedure or Ability has a captured argument vector, a controller and its own journal origin. Copying it creates a second origin. Replacing its procedure must preserve the parameter names, types and result type. An optional source link survives copying, retargeting, replacement and handoff. An author can withdraw a buried item by its linked subject without resolving the work above it.
- A suspended decision keeps its request ID and its initiating execution. Transferring the decision changes who may answer. Interrupts can themselves pause. Only the innermost offer is active. Revisions invalidate previously issued offers.

Journal positions, event handles and list handles are branch-local. Use typed events to carry evidence through authored inputs. A takeback or omission reserves discarded event identities and rejects stale references in surviving inputs. Use a fresh view after any revision change. A takeback rebuilds history and may change earlier positions. Never persist bare row numbers as external cross-session identifiers.

## Source lifetime

The Quali package (`games/quali/legacy_import/play.lua`) binds a printed Ability to the current role of a physical Card. The same identifier travels from Thoughts into the Arena and back to its owner's Zone. Only deployment is offered from Thoughts. Arena commands check both current presence and controller. A passive has no player command.

Source loss and target loss have different timing. A departing source withdraws its linked pending work during LeaveArena and publishes Fizzle. A declared target is rechecked by the resolving program. Already resolving work has left the queue. A Trigger designed to outlive its source can instead capture a persistent identity and a historical event, as in the [inheritance test](../tests/features/state/creation/inheritance.lua).

## Settlement and reconstruction

One input publishes one revision. Entering a request publishes the work already done. A rejected answer leaves that committed request available. An explicit denial inside a synchronous attempt restores the local checkpoint and retains a reason. A structural failure rejects the whole input. An unhandled denial also rejects the input.

Each transaction saves control state, including pending work and paused frames, and records edits to touched fields and live memberships. Rollback reverses those edits, restores index membership and truncates tentative journal and list suffixes. A fork copies the whole branch and shares its catalog. Historical reads search the entity lifetime and field change indexes, treating each batch as one moment. The named occurrence index supports ordinal reads, counts and frozen event windows. A window snapshots positions on entry, so publishing another matching fact cannot extend the loop. The loop and its cursor survive a request and restore. An execution can have both a resolving parent and a prior enqueue or copy as causes. Historical reads remain separate evidence links.

Bindings live in the same journaled state as other entities. The game decides which events end them and which derived values should be frozen. For example, an Attack captures its effective attributes when queued. Damage prevention reads live grants when the hit lands. The same grant lifetime machinery supports both decisions.

| Operation | Meaning |
| --- | --- |
| Restore | Decode the state, random stream, journal, inputs, queue and paused frames against the original catalog. |
| Replay | Run accepted inputs again from the original setup. Optional omission is a trusted counterfactual tool. |
| Repeat | Start a fresh invocation from an eligible completion's effective arguments under current rules. |
| Compensate | Declare a new action that reverses a previous effect while leaving both actions visible. |
| Retract | Rebuild surviving inputs and retain cancellation markers. The removed action stops contributing to effective history. |

An authored retraction is terminal for a fresh void command. It targets a prior root command that completed in one revision. Rebuilding rejects crossed choices or allocations, dependent answers, incompatible bindings and invalid surviving inputs. The game defines when a takeback is legal. The duel allows exact inverses within the current movement phase.

## Remaining boundaries

The ABI is trusted. Trusted game programs can address declared fields. Restricted Abilities use the exported vocabulary. All entities share one field vocabulary. A production content system needs capability restrictions, versioned migrations and stronger schema guarantees. Viewer projections protect designated fields only. Games must audit what options, stable IDs and previews reveal. The local receipt cache is per endpoint and is lost on rebind.

History, lists, accepted inputs and receipt caches grow without retention. The [viewer](../docs/decisions.md) probes candidate commands in rollback transactions and forks only for an explicit resulting-state preview. Read-only queries borrow the current state and discard temporary journal and collection suffixes. Rebuilding a takeback starts at setup. These are measurable costs for long matches. Host queries and probes use a [bounded revision cache](../docs/performance.md). In-program queries evaluate against the current transaction. There is no general dependency solver for conflicting or cyclic continuous effects. See the coverage report (`games/quali/docs/coverage.md`) for the game-specific boundaries.
