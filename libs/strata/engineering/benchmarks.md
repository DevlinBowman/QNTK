# Strata benchmark results

[Engineering notes](README.md) · [Performance guidance](../docs/performance.md)

## Reproduce the measurements

Run from the Strata root. Substitute the platform library extension as needed. These stress fixtures run independently of the ordinary test suite.

```sh
cmake -S . -B build-release -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF
cmake --build build-release
lib=build-release/libstrata.dylib
luajit tools/audit/lookup.lua "$lib" scan
luajit tools/audit/lookup.lua "$lib"
luajit tools/audit/sparse.lua "$lib"
luajit tools/audit/inventory.lua "$lib"
luajit tools/audit/throughput.lua "$lib"
luajit tools/audit/stability.lua "$lib"
```

The following results are local measurements on 13 December 2026. They describe these particular workloads. The tests assert correctness independently of speed.

### Grid-backed Zone

The [inventory fixture](../tools/audit/inventory.lua) creates 100,000 live entities and places 513 items in one Zone on a 1,000 × 1,000 grid. It probes 1,024 distinct `Pack.move.allowed` destinations with 512 occupied. The numbers below measure CPU time per batch over 21 trials of a local Release build. Setup, item placement and the separate 50,000-Ability workload are outside the measurement.

| Decision cache | Median | 95th percentile |
| --- | ---: | ---: |
| Cleared before each batch | 4.832 ms | 5.313 ms |
| Retained at the same revision | 0.135 ms | 0.167 ms |

All 22,528 repeated lookups across the warm trials and one diagnostic probe reused the previous decisions. The test checks every blocked reason and verifies that a committed move invalidates the old answer. The cold trials retain native field and membership indexes. These timings cover rule checks, excluding full command execution and rendering.

### Sparse lookups

[The distinct-proposal fixture](../tools/audit/lookup.lua) adds 5,000 unused definitions and up to 1,024 unrelated live entities. For 24 distinct proposals at the largest size, the original scan took about 95 ms. After the runtime changes the scan took about 15 ms, and the indexed version about 0.22 ms. The scan invokes the Permanent predicate on every live entity. The indexed rule only invokes it on matching locations. Authors who observe predicate invocation history should account for that distinction.

[The sparse board](../tools/audit/sparse.lua) addresses 1,000 × 1,000 cells by integer key. There are 50,000 positioned entities and 50,000 active restrictions on distinct cells. Every restriction was established by a different generated Ability. The board uses sparse state. It does not construct a million entities or enumerate every possible action. Half the proposals pass, one quarter hit occupants and one quarter hit restrictions. Warm checks use the same revision and arguments. The fixture asserts the cache hit count and verifies rejected reasons.

A release run after the stability checks measured the following CPU times for viability batches over 21 trials. Cold runs clear the cache before timing. Warm runs reuse the same proposals. Retrieving the full verdicts afterward is outside the timed section.

| Proposals | Cold median | Cold p95 | Warm median | Warm p95 |
| ---: | ---: | ---: | ---: | ---: |
| 24 | 0.037 ms | 0.122 ms | 0.003 ms | 0.004 ms |
| 1,024 | 1.642 ms | 2.015 ms | 0.147 ms | 0.152 ms |

### Serial execution

[The throughput fixture](../tools/audit/throughput.lua) uses the same population. One variant evaluates a distinct Ability value and writes a field. The checked version invokes an exported procedure, checks bounds, occupancy and protection, writes the restriction and publishes a fact. Each run executes all 50,000 definitions in deterministic order. The groups of 250 activations share one transaction per group. Individual submissions have separate revisions. The catalog, activation wrappers, branch copying and verification are outside the timing window. The timer uses the Unix gettimeofday interface. These measurements include chain identity and completion indexing. Each checked activation emits one ordinary fact.

| Work for 50,000 activations | Inputs | Median elapsed across five runs | Journal rows | Saved bytes |
| --- | ---: | ---: | ---: | ---: |
| Simple, groups of 250 | 200 | 42.45 ms | 150,400 | 20,483,190 |
| Simple, individual | 50,000 | 101.17 ms | 250,000 | 34,244,598 |
| Checked, groups of 250 | 200 | 91.77 ms | 300,400 | 39,633,190 |
| Checked, individual | 50,000 | 155.75 ms | 400,000 | 53,394,598 |

[Stability verification](../tools/audit/stability.lua) checks the first and last chain openings and finishes, checks all 50,000 resulting fields, samples both indexes and allowed proposals, rejects an illegal action and compares complete saves after restore and deterministic replay. The largest case used about 80% of the 64 MiB checkpoint limit. That limit applies to serialized data. It is not a bound on live memory. Long matches need a separate retention strategy. An entire 50,000-effect burst exceeds a 16.7 ms frame budget in all four configurations. A single action with 50,000 genuinely interacting listeners, long queues, large shared buckets or arbitrarily deep cascades has different costs and still faces the normal execution limits.
