# QNTK libraries

Open a library's README for its public API. Use the source guide to find the module that owns a behavior and the test that checks it.

| Library | Start with the behavior | Source guide | Headless check from the checkout root |
| --- | --- | --- | --- |
| [Strata](strata/README.md) | Rules, legal actions, history and replay | [From declarations to execution](strata/lua/standard/README.md) | `./tools/check.sh strata` |
| [Forma](forma/README.md) | Layout, drawing, motion and input | [From declarations to a screen](forma/forma/README.md) | `./tools/check.sh forma` |
| [Porta](porta/README.md) | Participants, choices, delivery and recovery | [From a seat to a client](porta/porta/README.md) | `./tools/check.sh porta` |
| [Memoria](memoria/README.md) | Saving, migration and recovery | [From a record to stored bytes](memoria/memoria/README.md) | `./tools/check.sh memoria` |

## Where a change belongs

- The public Lua entry point exposes the library. Implementation directories name the capability and the work performed there. Strata also has a native [public header](strata/include/strata.h) and [implementation](strata/src/).
- Put behavioral checks in `tests/features/` under the corresponding capability. Shared fixtures belong in `tests/support/`. Keep optional adapter checks with the library that provides the adapter.
- Keep design decisions in `engineering/` and user guidance in the library README or `docs/`. A library's own build and audit scripts belong in its `tools/` directory.
- [QNTK](../qntk/README.md) coordinates libraries. [Integration tests](../tests/integration/) follow a complete operation across them. All [examples](../examples/README.md) live at the checkout root.
