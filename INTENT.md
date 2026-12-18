# QNTK intent

**Developers describe their game. QNTK assembles the environment that runs it.**

**Each library must remain fully capable within its own domain when QNTK is removed.** QNTK is a façade. It makes the libraries easier to use together by exposing their public APIs, connecting them and coordinating work across their boundaries.

For every new capability, run a test against its owner with QNTK absent. Then test the wiring through QNTK. If removing the façade removes a rule, decision, input behavior or storage guarantee, move that behavior into its owning library.

Use [current direction](current/README.md) to find the active priorities, acceptance cases and verification evidence across libraries.

## Compose concepts by reference

**A developer can name a whole behavior, use it as a part of another behavior and still address each part independently.** A concept matters as soon as the author gives it meaning, even if it appears once or shares its entire implementation with another concept.

Apply [Strata’s design principles](libs/strata/engineering/goal/implementation-guide.md) across QNTK. Preserve the relationships between the declaration, each use, the player's choice and what the rules actually did. The developer should be able to change one part without rebuilding the connections around it. Use the [composition review](docs/architecture.md#review-a-composition) for changes at any layer.

## Identity is a framework contract

A thing declared once retains its meaning through selection, preview, input, execution and recovery. Every boundary must identify the owner, lifetime and permitted translation of each reference. A stable game object may receive new permissions on every turn. Old permissions must expire even when undo restores an identical position.

The [identity and consistency contract](docs/identity.md) defines the guarantees and the tests that must accompany changes. [Input bindings](docs/input.md) apply them across devices.

## Dependency direction

The [QNTK package](qntk/README.md) sits beside [the standalone libraries](libs/). Keep cross-library coordination in QNTK and each capability inside the library that owns it.

Applications may use QNTK or any library directly. QNTK depends on the libraries through their public contracts. A library must remain usable without QNTK or its siblings. Optional adapters load only the dependencies they connect.

| Owner | Authority |
| --- | --- |
| Strata | Rules, validation, execution, history and replay |
| Porta | Participants, decisions, previews and delivery |
| Forma | Components, layout, drawing, selection, device input and gestures |
| Memoria | Storage, verification, publication and recovery |
| QNTK | Discovery, configuration, binding, lifecycle, coordination and cross-library failure handling |
| Game | Rules and content, disclosure, who acts, when play ends, presentation and product policy |

## What a developer can rely on

- Declare each fact once. Preserve the exact actions and choices published by the rule owner all the way through input. A preview cannot advance or persist play.
- Provide a conventional path with explicit opt-ins for durable writes and replacing an existing game. Keep the game in charge of save identity and compatibility.
- Give the screen the current participant's published data and scoped operations. Keep authority, storage and private views with the host.
- Keep a working position through failed saves and failed replacement. Surface errors to the caller. Releasing a match must retire its participants.
- Allow multiple headless matches. Window callbacks belong to an explicitly selected application adapter. Loading the toolkit alone must never start an application.
- Keep library-specific behavior in its existing owner. Check existing adapters before adding a convenience. Use a second game to verify that a shared mechanism works independently of the first game's policy.

## How we evaluate changes

Use [chess](examples/chess/README.md) as the developer experience benchmark. Track the code an author maintains, the decisions they must make and what survives a failure. Keep the visible behavior, current-format save compatibility and rule coverage intact. The chess example ships only the current rulebook. Validate shared behavior against another rulebook. A lower line count alone cannot justify hiding game policy, compressing code or duplicating library internals.

[Current API](docs/quickstart.md) · [Boundaries and recovery](docs/architecture.md) · [Measurements](docs/chess-benchmark.md)
