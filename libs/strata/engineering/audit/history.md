# History retention and the Iblis mirror

> Historical references to external game files and commands use the original sandbox layout.

16 December 2026 · [Policy](../../docs/performance.md#choose-a-history-policy) · Benchmark (`tests/integration/history_benchmark.lua`) · Differential test (`tests/integration/history_match.lua`) · [Raw timings](history.tsv)

The original engine committed two execution records for every query invoked by a command, even when nothing could inspect that query later. In the seed 42 mirror, 45,732 of 56,579 records were query openings and completions. A game could stop asking a question, but had no way to release the resulting trace and keep the rule unchanged.

## Same match, three runs of the engine

Both players used the released Iblis deck. Start and 241 player submissions reached a player one win in round nine with champion health 16 and 0. The original SDK and the new default inspection SDK produced byte-identical saves. Automatic retention here means replay mode with the current rulebook. The round policy (`quali-on-strata/app/history.lua`) also keeps the viewer's activity sources and retires OrderClosed, CountersChanged and the Exert and Aura payment receipts at round settlement. These are fixture choices. Strata contains no game names or round convention.

| Measurement | Before | Automatic | Automatic with round policy |
| --- | ---: | ---: | ---: |
| Retained journal rows | 56,579 | 8,302 | 8,260 |
| Save bytes | 7,253,036 | 1,349,093 | 1,342,531 |
| Session admission | 65.74 ms | 71.92 ms | 70.54 ms |
| Start through final view | 449.66 ms | 336.13 ms | 336.74 ms |
| Save | 16.77 ms | 3.13 ms | 3.09 ms |
| Replay | 22.90 ms | 18.46 ms | 20.76 ms |
| Fork and release | 3.63 ms | 0.92 ms | 0.89 ms |

Automatic retention saved 5,903,943 bytes. The four round limits saved a further 6,562 bytes. Use automatic retention first in this workload. A round boundary is more useful for enforcing an authoring constraint than for saving space here. The extra cleanup cost is visible during replay. Admission has to walk the programs once and costs about 5–6 ms more.

Local Release builds, seven fresh LuaJIT processes per condition, rotating execution order. Each process warmed the inspection loader once before measurement. CPU times are medians from `os.clock`. Assembly of the rulebook and fixture policy precedes the timer. Play includes viewer projection, route expansion, strategy and commands. Verification runs separately. Each fork sample averages ten fork and release operations. The ranges for playing with and without round cleanup overlap. No interactive latency or cross-machine speed claim follows from this run.

Three separate process runs per condition measured the peak resident set with the child process resource usage returned by `wait4` on macOS. The original peaks were 200,589,312, 188,497,920 and 196,853,760 bytes. The round policy peaks were 128,040,960, 128,925,696 and 132,907,008 bytes. The median fell 34.5%. These totals include Lua, rulebook assembly, saves, restoration, replay and temporary branches.

## What was checked

The differential test plays through two real viewer pairs. It translates only their distinct viewer namespace prefixes. It compares every requested view, expansion and submission response, the selected seat, retained facts, writes, samples, lifecycle changes and settled work. Each session must also reproduce its own checkpoint after restore and replay. A test caught a missing takeback on input 14 when an ordering marker was treated as a gameplay effect. The takeback verifier now accepts that marker. A second mirror at seed 2 finished after 583 submissions in round 16. It retained 18,453 rows and 2,791,773 bytes with the round policy, compared with 129,546 rows and 16,395,883 bytes under inspection.

Use two installed SDKs from the Strata directory. The first must be the original build, including its Lua modules and header. The second is the updated build. The last command runs the side-by-side test on the updated library. Pass 2 as the final argument for the longer match.

```sh
luajit tests/integration/history_benchmark.lua "$OLD_SDK" before
luajit tests/integration/history_benchmark.lua "$NEW_SDK" replay
luajit tests/integration/history_benchmark.lua "$NEW_SDK" round
luajit tests/integration/history_match.lua "$NEW_SDK/lib/libstrata.dylib"
```

## Limits of the result

The [collection and state lifetime audit](lifetimes.md) measures the remaining growth, compares the standard and activity-enabled viewers, and tests a reversible encoding of all 29 checkpoints.

The journal still records command structure, state deltas, queue transitions, causal links and any evidence the plan cannot safely narrow. The immutable list store can grow. Live indexes and mutable state still cost space per branch. Input logs grow in replay mode and whenever a reachable correction requires reconstruction. Period limits apply to standalone fact payloads. A retained identity can outlive its payload. Arbitrary predicates and linked periods use the full evidence path. The [planner](../../tests/features/history/retention/history_planner.lua) and [restricted roots](../../tests/features/history/retention/history_roots.lua) tests cover independent games and do not depend on the Iblis strategy.
