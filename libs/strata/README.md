# Strata

Strata is a library for authoring and enforcing game rules. You define the concepts and relationships in your game, the actions that operate on them, and the commands and abilities that can invoke those actions.

Strata evaluates those declarations against the current match. It applies accepted changes, enforces declared constraints and maintains a history your rules can query. Your application supplies player decisions and presents the results.

[A note from the author](docs/authors-note.md) · **[Get started](docs/start.md)** · **[Standard library by purpose](docs/standard-calls.md)** · **[Authoring Handbook](docs/handbook/README.md)** · [Subject index](docs/handbook/index.md) · [Documentation](docs/README.md) · [Examples](../../examples/strata/README.md)

**[Current design goal](engineering/goal/README.md)** · **[Normative implementation guide](engineering/goal/implementation-guide.md)** · [Approved design](engineering/goal/engine-design.md) · [Composition checks](engineering/audit/design-tests.md#composition-checks-for-every-family)

## Run it

Build the shared library with CMake 3.16 or later, a C compiler and a C++17 compiler. Install LuaJIT to use the Lua binding and run the Lua examples. Native hosts can use the C API directly.

```sh
cmake -S . -B build -DBUILD_TESTING=ON
cmake --build build
ctest --test-dir build --output-on-failure
```

When `examples/strata/` is present at the QNTK root, CTest also runs matches and checks that use those rulebooks. A standalone Strata checkout runs the remaining tests without the example files.

Run `ctest --test-dir build -L adequacy --output-on-failure` for the [composition contracts and mutation audit](engineering/audit/test-adequacy.md). LuaJIT runs the contracts. Python 3.7 or later enables the fault-injection test. Check that `contract_mutations` appears when using the score. Run `python3 -B tools/audit/adequacy/native.py` separately to build and check the native selection, capacity, input and replay faults in a temporary directory.

Run `python3 -B tools/audit/coverage/run.py --require-functions --require-decisions` to check [standalone execution coverage](engineering/audit/test-adequacy.md#measure-execution) with Clang, LLVM and LuaJIT. This runs the Strata scenarios without Quali or injected faults. The first line gives the output directory. It includes Lua and native branch reports with source locations. Add `--baseline <earlier-run-directory>` to fail on lost outcomes in unchanged files.

The tests adapt to the available bindings. For older CTest versions, run `ctest --output-on-failure` inside `build`. For a library-only build use `-DBUILD_TESTING=OFF` and skip CTest.

[Write a first command in Lua](docs/start.md) or [embed Strata in C](docs/native.md). Both walkthroughs start with an empty project and use the library you just built.

## Embed Strata

To consume Strata from another project, run `cmake --install build --prefix /path/to/strata` after building. Keep the installed `include`, `lib` and `lua` directories together. The LuaJIT frontend reads the installed C header.

## Choose a starting point

| I want to… | Read |
| --- | --- |
| Find the code behind a standard rule | [Source guide](lua/standard/README.md) · [Public exports](lua/standard.lua) |
| Find tests for a rule or run one family | [Feature tests by behavior](tests/features/README.md) |
| Explore the current feature set | [API map](docs/handbook/map.md) · [Build the offline reference](tools/api_map/README.md) |
| Turn my own rules into a game | [Authoring Handbook](docs/handbook/README.md#chapter-index) and [design worksheet](docs/handbook/worksheet.md) |
| Understand what runs when | [Core concepts](docs/concepts.md) |
| Design a rulebook or write abilities | [Publish a game API](docs/rulebook.md) |
| Turn prose into an ability or inspect its aliases | [Author abilities from prose](docs/prose.md) |
| Find missing rules and check Ability packages | [Verify the rulebook](docs/handbook/testing.md#verify-the-rulebook-before-play) |
| Add zones, permissions and deadlines | [Build an inventory](docs/standard.md) |
| Drive a match with LuaJIT | [Lua session reference](docs/lua.md) |
| Connect a UI or bot | [Player views and messages](docs/players.md) |
| Explain why an input failed | [Troubleshooting](docs/troubleshooting.md) and [diagnostics](docs/decisions.md#trusted-diagnostics) |
| Embed Strata in a native application | [C walkthrough](docs/native.md) and [public header](include/strata.h) |

## Project status

Strata is experimental. Its C++17 runtime exposes a C API. LuaJIT is an optional authoring and host binding. Setup compiles declarations into native programs. A native application can run without Lua.

Use a trusted host with one caller at a time per handle. The player protocol assumes the host binds each player to the right endpoint. Authentication, transport and durable receipts belong to the application. Treat saved matches as trusted data tied to the matching catalog and checkpoint version.

**Upgrading an existing game?** Use [event handles](docs/api.md#evidence-available-inside-rules) in authored history. The current checkpoint format is `STRATA05`. Earlier formats require a fresh match.

For performance and memory considerations, see [planning lookups and history](docs/performance.md).
