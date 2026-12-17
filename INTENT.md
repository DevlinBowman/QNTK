# QNTK intent

**Developers describe their game. QNTK assembles the environment that runs it.**

QNTK is a unified development framework built from four independently usable libraries. Each library owns a capability. QNTK owns the conventions, defaults and coordination that make those capabilities work together. A developer can start with one example, follow a move through it, then learn individual APIs as needed.

Use [current direction](current/README.md) to find the active priorities, acceptance cases and verification evidence across libraries.

## Dependency direction

Applications may use QNTK or any library directly. QNTK depends on the libraries through their public contracts. A library must remain usable without QNTK or its siblings. Optional adapters load only the dependencies they connect.

| Owner | Authority |
| --- | --- |
| Strata | Rules, validation, execution, history and replay |
| Porta | Participants, decisions, previews and delivery |
| Forma | Components, layout, drawing and input regions |
| Memoria | Storage, verification, publication and recovery |
| QNTK | Discovery, configuration, binding, lifecycle, coordination and cross-library failure handling |
| Game | Rules and content, disclosure, who acts, when play ends, presentation and product policy |

## What a developer can rely on

- Declare each fact once. Preserve the exact actions and choices published by the rule owner all the way through input. A preview cannot advance or persist play.
- Provide a conventional path with explicit opt-ins for durable writes and replacing an existing game. Keep the game in charge of save identity and compatibility.
- Give the screen the current participant's published data and scoped operations. Keep authority, storage and private views with the host.
- Keep a working position through failed saves and failed replacement. Surface errors to the caller. Releasing a match must retire its participants.
- Allow multiple headless matches. Window callbacks belong to an explicitly selected application adapter. Loading the toolkit alone must never start an application.
- Keep library-specific behavior in its existing owner. Check existing adapters before adding a convenience. Introduce shared behavior when separate games can use the same contract.

## How we evaluate changes

Use [chess](examples/chess/README.md) as the developer experience benchmark. Track the code an author maintains, the decisions they must make and what survives a failure. Keep the visible behavior, save compatibility and rule coverage intact. Validate shared behavior against another rulebook. A lower line count alone cannot justify hiding game policy, compressing code or duplicating library internals.

[Current API](docs/quickstart.md) · [Boundaries and recovery](docs/architecture.md) · [Measurements](docs/chess-benchmark.md)
