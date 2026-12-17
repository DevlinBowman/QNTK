# Strata engineering notes

[User documentation](../docs/README.md) · [Authoring Handbook](../docs/handbook/README.md)

These notes track design decisions, experiments and implementation work. The [current API contract](../docs/api.md) describes the interface applications can use.

- [Current goal](goal/README.md) preserves the approved design and the order of implementation.
- The [implementation guide](goal/implementation-guide.md) governs Strata and every consuming game.
- [Design and ownership](design.md) explains how the runtime and game rules divide responsibilities.
- [Interaction contracts](interaction-contracts.md) defines proposed guarantees and acceptance tests.
- [Progress](progress.md) records exercised behavior and outstanding limits.
- [Benchmark results](benchmarks.md) documents workloads, measurement methods and local results.
- [Ownership audit](audit/ownership.md) tracks which questions each owner can answer through the public API, the evidence, and the next discriminating tests.
- [Design audit](audit/index.md), [evidence](audit/evidence.md) and [open design tests](audit/design-tests.md) preserve the original review and follow-up work.

The separate Quali checkout owns game-specific tests and coverage. Historical notes may cite source paths in that checkout.

## Build the public manual

From the Strata directory, run `python3 tools/manual/build.py build/strata-manual.pdf` with Python 3.9 or later, Pandoc and Typst. This build uses Pandoc's GFM reader and Typst writer. The current layout was checked with Pandoc 3.8.2.1 and Typst 0.13.1.

The [chapter list](../tools/manual/build.py) selects public guides under `docs/`. Keep implementation notes with their example projects and engineering evidence here. Links to optional projects print as source paths. Only chapters in the list enter the manual.

When adding a public guide, describe the engine contract first. Identify the decisions left to the author or host, then introduce the particular game and its assumptions before using its terminology. Give the page a title and a navigation row, add it to the [documentation index](../docs/README.md) and include it in the appropriate manual section.
