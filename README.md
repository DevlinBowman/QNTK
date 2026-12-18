# QNTK

**Quanta Software Development Toolkit** coordinates Strata, Porta, Forma and Memoria for local games. A game supplies its rules, public information and interface. QNTK handles setup, turns, saves and the desktop lifecycle. Each library also has a standalone entry point.

[Start a game](docs/quickstart.md) · [Framework intent](INTENT.md) · [Input](docs/input.md) · [Identity](docs/identity.md) · [Chess benchmark](docs/chess-benchmark.md)

| Library | Start here | Engineering |
| --- | --- | --- |
| [Strata](strata/README.md) | [Write a rule](strata/docs/start.md) or [build a game](strata/docs/handbook/README.md) | [Design and evidence](strata/engineering/README.md) |
| [Forma](forma/README.md) | [Mount an interface](forma/docs/using-components.md), [use controls](forma/docs/standard-library.md) or [draw a board](forma/docs/pixel-arena.md) | [Design goals](forma/engineering/goal/README.md) · [Evidence](forma/engineering/progress.md) |
| [Porta](porta/README.md) | [Bind a player](porta/README.md#start-a-session), [host rooms](porta/docs/hosting.md) or [attach a transport](porta/docs/network.md) | [Session design](porta/engineering/goal/README.md) |
| [Memoria](memoria/README.md) | [Save a record](memoria/README.md#save-and-load), [group related changes](memoria/README.md#save-related-records) or [restore a match](memoria/README.md#save-a-strata-session) | [Storage design](memoria/engineering/goal/README.md) |

## Play chess with all four libraries

Run [two-player chess](examples/chess/README.md) from the QNTK root with LÖVE 11.x. The launcher builds Strata on first use if needed.

```sh
./bin/qntk examples/chess
```

After [linking the launcher](docs/quickstart.md#use-qntk-from-any-game), run `qntk .` from the game directory or `qntk dev .` for the macOS inspector.

Try e2 to e4. [The game declaration](examples/chess/game.lua) connects chess to the [framework](qntk.lua). Use `./bin/qntk test examples/chess` to exercise it without a window.

## Check interoperability

Run from the repository root with CMake, C and C++17 compilers, Lua, LuaJIT and Python 3 installed. The [development guide](docs/development.md) lists focused checks and platform details.

```sh
./tools/check.sh integration
```

The [integration test](tests/integration/continuation.lua) restores a pending decision into a fresh host, checks the private view, submits the choice through Forma and compares the outcome with replay. It runs without a display or an external game checkout.

## Work on QNTK

- [Architecture and interoperability](docs/architecture.md) explains where a change belongs and what crosses each boundary.
- [Development and verification](docs/development.md) covers the working tree, focused checks and remaining gaps.

This checkout is the development source for the toolkit. Quali is a separate consumer. Its applications, art, deployment and game-specific comparisons remain with the game.
