# Development and verification

[QNTK](../README.md) · [Architecture](architecture.md)

## Run a focused check

From the QNTK root, use `./tools/check.sh` for the full headless suite. Select a smaller check when working in one domain.

| Argument | What runs | Requirements |
| --- | --- | --- |
| `qntk` | [QNTK package](../qntk/README.md), decision controls, match recovery and save migration | Native build tools and LuaJIT |
| `strata` | Native build, CTest, Lua contracts, inventory and mutation checks | CMake 3.16+, C, C++17, LuaJIT and Python 3 |
| `forma` | Component, layout, input, playback, resource and geometry suites with recorded graphics | Lua and LuaJIT |
| `porta` | Independent provider, participants, delivery, rooms, recovery, projections and simulated discovery | Lua and LuaJIT |
| `memoria` | Portable records, filesystem locking, interrupted writes and recovery | Lua and LuaJIT |
| `inspector` | [QNTK Inspector](../inspector/README.md), motion overrides, local presets and headless chess pickup | Native build tools, Lua and LuaJIT |
| `integration` | Build Strata, run Memoria including a disk checkpoint, exercise Porta's adapters and check [a pending decision](../tests/integration/continuation.lua) and [external chess](chess-benchmark.md) plus the [framework contract](../qntk/tests/matches.lua) | Native build tools, Lua, LuaJIT and Python 3 |
| `docs` | Check local Markdown file paths | Python 3 |

The shared runner targets macOS and Linux with a single-configuration CMake generator. The initial development checks used macOS arm64, Lua 5.5 and LuaJIT 2.1. Install the listed tools before a full run. Strata's own CMake project can omit optional checks when dependencies are missing. LÖVE is only needed for live graphics examples and the separate native display checks.

The default native build is local to `libs/strata/build/`. Set `QNTK_BUILD_DIR` to use a different build tree. Always build the shared library from the same source as the Lua binding and header. With the default build, run the integration test directly on macOS with `luajit tests/integration/continuation.lua libs/strata/build/libstrata.dylib`. On Linux use `libs/strata/build/libstrata.so`.

## Source and documentation

- [QNTK](../qntk/README.md) owns match orchestration, interaction bindings and the optional desktop lifecycle. Keep framework tests in [its test directory](../qntk/tests/).
- The four standalone directories under `libs/` contain their own implementations and tests. Keep API and detailed design changes beside the code that owns them. Strata's [implementation guide](../libs/strata/engineering/goal/implementation-guide.md) and [ownership inventory](../libs/strata/engineering/audit/ownership.md) apply within their stated scope.
- Put cross-library behavior in [architecture](architecture.md). Link to the owning reference for fields, methods and error semantics. Keep the root README as a route into the project.
- Keep all examples in [examples/](../examples/README.md). Group library demonstrations by library and give cross-library games their own directories.
- Use `tests/integration/` for checks across multiple libraries. A change to a shared interaction should have a headless case showing its successful result and what happens on interruption or rejection.
- Use `tools/` for repository checks. Library-specific tooling stays local. Strata's [offline reference](../libs/strata/tools/api_map/README.md) is generated from the checked-in task map and public exports.

## Using a tested checkout

Run `./bin/qntk check` from a selected checkout for the full headless suite. Use `./tools/check.sh integration` for the cross-library checks and `python3 -B tools/chess_benchmark.py --test` for the standalone chess benchmark. The launcher builds a missing engine. Use `./bin/qntk build` after native source changes.

Keep the game and the SDK in separate repositories. Once a tested SDK commit exists, record its Git revision with the game and select the launcher from a checkout pinned to that revision. A working directory with uncommitted changes is a development dependency. For upgrades, check the candidate revision with its own build directory, run the external game's tests and verify existing saves before switching the game. A checkout path alone does not pin a version.

## Separation from Quali

The initial import used working sources from the four sandbox libraries, including uncommitted changes. The sandbox remains a separate snapshot. There is no automatic synchronization. Develop reusable capabilities here and integrate an explicit SDK revision into the game when it is ready.

The game checkout retains its Strata rulebook and comparison fixtures, Forma migration experiments, network host and transport examples, profile codecs and collection benchmarks. Historical engineering notes preserve the original evidence and identify external source paths as text. Their older measurements describe those experiments. Run the current checks for this checkout.

## Limits of the current evidence

The integration test restores a pending choice through Memoria's memory backend. [Disk continuation](../libs/memoria/tests/integration/strata.lua) and [interrupted publication](../libs/memoria/tests/features/backends/files.lua) have separate tests. A live host reconnect and a process restart make different promises. A complete application restart with a real remote participant remains an integration question.

The runner uses headless graphics and simulated datagrams. Native rendering, real network transport, a full game migration and cross-platform release compatibility require separate evidence. The repository currently contains development sources only.
