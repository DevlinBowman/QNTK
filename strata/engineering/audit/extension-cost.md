# What did the next combination cost?

Record each independently testable combination once per batch. Choose the deepest layer that actually had to change. Use content for existing declarations, rulebook for a new game policy, standard for shared Lua mechanics or authoring, native for the runtime or its C interface, and tooling for host analysis only. Mark unexplained cases open. Track duplicate paths retired and special handlers separately. An existing benchmark establishes a cost, never an extra successful combination.

Run `python3 -B tools/audit/extensions.py` from the Strata root to check the evidence links and total the rows by batch. Keep runtime measurements in [performance](../../docs/performance.md).

| Batch | Combination | Layer | Result | Evidence |
| --- | --- | --- | --- | --- |
| 2026-12-16 | Reject an array gap before a requirement or an Ability instruction can be dropped | standard | verified | [Admission](../../tests/features/authoring/inputs/admission_lists.lua) |
| 2026-12-16 | Express a missing concept by name and get the same parameter diagnostic as a tuple | standard | verified | [Requirements](../../tests/features/authoring/inputs/admission_lists.lua) |
| 2026-12-16 | Drain 1,504 pending operations of 16 types in one input under both tie orders | native | verified | [Ranks](../../tests/features/queue/selection/rank_scale.lua) |
| 2026-12-16 | Keep hidden-state attempts private by default through direct and expanded routes | standard | verified | [Offers](../../tests/features/player/decisions/offered_routes.lua) |
| 2026-12-16 | Distinguish conditional recursion from a cycle with no base case | tooling | verified | [Analysis](../../tests/features/authoring/analysis/analysis.lua) |
| 2026-12-16 | Compare a lazy local predicate across a mandatory treatment | standard | verified | [Conditions](../../tests/features/settlement/conditions.lua) |
| 2026-12-16 | Count inside a nested visit after another occurrence outside it | standard | verified | [Intervals](../../tests/features/history/projection/history_intervals.lua) |
| 2026-12-16 | Discover a mandatory prompt with no admissible answer on a fork | tooling | verified | [Exploration](../../tests/features/authoring/analysis/explore.lua) |
| 2026-12-16 | Resolve a buried protection that schedules a response and invalidates another item | content | verified | [Resolution](../../tests/features/timing/execution/resolution.lua) |
| 2026-12-16 | Preserve a pending command, list handles and work beyond 64 MiB | native | verified | [Checkpoints](../../tests/features/session/checkpoint_stream.lua) |
| 2026-12-16 | Prove a closed cycle cannot reach a finish, then supply a working exit | tooling | verified | [Reachability](../../tests/features/authoring/analysis/finite_exploration.lua) |
| 2026-12-16 | Rerank buried work across rewrites, refusal, copies and restoration | native | verified | [Rank changes](../../tests/features/queue/selection/ranked_updates.lua) |
| 2026-12-16 | Reconsider membership through creation and retirement beyond the world list limit | native | verified | [Lifetime boundaries](../../tests/features/settlement/contract_settlement_retirement.lua) |

The external Quali ordering fixture is tracked with the game and excluded from the standalone totals. The buried response is an unchanged control. No card-specific handler was added. One interpreted rank scan was retired. Both priority and standalone resolution still use the same plan. Named requirements normalize to the existing check representation. Live progress and exploration share the same evidence classifier. A public offer and a claim of legality remain separate because they convey different information.
