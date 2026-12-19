# Identity and consistency across QNTK

[Framework intent](../INTENT.md) · [Input API](input.md) · [Architecture](architecture.md)

## One meaning from declaration through execution

A game defines what a thing is. Every subsystem referring to that thing must preserve its identity within the lifetime granted by its owner. A translation at a boundary must be explicit, unambiguous and testable. Replacing one implementation must preserve what other participants can observe.

A square can survive a turn. Its available actions change. If a player selects e2, the highlight, pointer capture, controller focus, preview and eventual submission must all refer to that square and the same current choice. After undo, the square is still e2. The previous permission to move from it has expired.

## Ownership and lifetime

| Identity | Owner | Validity and evidence |
| --- | --- | --- |
| Game object | Game and Strata | The game declares stable domain keys within its rules and save format. Positions in a display list, localized names and geometry can change independently. |
| Public reference | Strata player surface | The surface decides what can cross the participant boundary. Keep opaque references scoped to the permitted viewer. |
| Participant | Porta | Seat, actor, physical device and connection can change independently. A physical controller never grants gameplay authority. |
| Public decision | Porta page | One opaque `decision` value per publication. Screen and host observe the same value. Compare only for equality in this process. |
| Action or answer | Porta decision | Pass the exact issued row. The framework rejects copies, changed public data, substitutions of submission fields, rows from another match and retired rows. |
| Accepted submission | Porta and Strata | The [receipt](quickstart.md#inspecting-accepted-results) identifies an accepted revision in this session branch. Its optional public rows carry viewer-scoped occurrence references. Neither the receipt nor its rows authorize a move. |
| Intent | Application input profile | One name across physical bindings. Input devices supply that intent to the same handler. |
| Presented object | Forma | The action key identifies the semantic target. The mounted owner and occurrence distinguish simultaneous visits and protect a held gesture. |
| Save generation | Memoria | A record name and compatible format identify the checkpoint stream. Restore creates fresh participant bindings and a new public decision. |

## Required behavior

1. **Expressiveness.** A game can use a simple source, target and choice interaction or bind the original rows directly. Multiple legal choices at one destination remain distinct. Ambiguous declarations fail before input.
2. **Composition.** Enabling a device, switching presentation or adding persistence preserves the rulebook and the participant's allowed decisions. The same intent on the same target must take the same route.
3. **Disclosure.** A screen receives the participant's published information. A focusable object may be inspected even when it has no legal moves. Interaction availability comes from the published decision.
4. **Lifetime.** A successful submission, replacement, resume or recovery creates a fresh decision. Closing a match retires it. Captures, previews and selections cannot authorize work in another decision or modal scope.
5. **Preview.** A forecast uses the same row as submission, on the authorized speculative branch. Preview, drawing, focus and cancellation must leave the authoritative checkpoint unchanged.
6. **Publication.** Prepare the next participant decision before saving. Publish it through QNTK after required storage succeeds. On failed play, rebind the previous position. If the game cannot rebuild its page, retire the old interaction and retain the prior session for [host recovery](quickstart.md). On failed undo or restart, keep the existing binding. These guarantees cover the local framework, including its scoped screen. Direct writes through trusted library handles bypass the coordinator.
7. **Failure.** Conflicts, missing choices and stale input fail without guessing the user's next choice. Disconnect, loss of application focus and cancellation end held input. A delayed release cannot commit a retired operation.
8. **Verification.** Change the declaration once and compare observable behavior through each supported route. Exercise rejection and interruption as well as success.

## Independent agreement tests for authored identity

Keep independent agreement tests as a permanent architectural requirement. An authoring feature that establishes an identity is complete only when tests demonstrate that compilation, execution, querying, inspection, restoration and replay all preserve that identity within its declared lifetime.

Derive the expected identity from the authored example. Check each stage independently against that expectation. Two consumers can agree on the same wrong answer if they share a lookup. The tests must catch a lost or misattributed identity even when the gameplay outcome stays the same.

## Evidence and limits

[Framework checks](../qntk/tests/matches.lua) exercise independent matches, recovery, prompts and answer substitution. [Identity checks](../examples/chess/tests/identity.lua) cover typed alternatives, equivalent-looking rows, stale actions and cross-device intent. [Device checks](../examples/chess/tests/devices.lua) compare serialized results and exercise held input and handoff.

Device ownership currently applies to one local screen and one active gesture. Logical IDs needed across a restart belong in the game definition and checkpoint. Process-local decisions, live rows, focus, device handles and gestures are transient. The framework does not infer permanent entity identity or migrate identifiers between rulebook versions.
