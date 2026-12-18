# Headless legality and projections

[Documentation](README.md) · [Rulebook](rulebook.md) · [C header](../include/strata.h) · [Lua binding](../lua/decisions.lua) · [Executable cases](../tests/features/player/decisions/decisions.lua)

## React to a rejected action

When a rule rejects an input, the Lua host receives a third return value identifying the operation that refused it. Strata supplies the structure of the report. Your rulebook supplies the operation names, conditions and reasons.

**Movement example.** A sample game defines a `Step` command that calls its `Move` procedure. The game forbids entering an occupied space. Here is how to find out which check stopped a proposed step.

```lua
local S = require("lua.strata")
local s = S.open(arg[1], dofile("../../examples/strata/rulebook/game.lua"))
local value, reason, bounce = s:submit(1, "Step", {3,6})
assert(value == nil and reason == "Move.check.occupancy")
assert(bounce.operation == "Move" and bounce.parameter == "to")
assert(bounce.requested == 6 and bounce.effective == 6)
assert(s:revision() == 0)
```

The command was Step. Move rejected it. If a before rule redirected the Move to 7, the rejecting frame could instead report requested 6 and effective 7. The values belong to that frame. No history lookup is needed. Rejection rolls back the current input. A rejected answer preserves the earlier pause.

- On success the existing result is returned. Zero is a valid result, including for a pause.
- An uncaught guard or explicit denial returns `nil, reason, bounce`. A denial handled by an atomic attempt stays inside that attempt.
- API errors such as stale revisions, malformed arguments and execution faults return `nil, message` without a bounce. Treat them separately from a rules decision.

## Check a set of proposals

Use [viability and lookup reuse](performance.md) for a boolean mask or repeated requests. A rejected probe keeps its reason even when a caller initially asks only for viability.

```lua
local S = require("lua.strata")
local s = S.open(arg[1], dofile("../../examples/strata/rulebook/game.lua"))
local checks = s:probe(1, {
    {command="Step", args={3,6}},
    {command="Step", args={3,7}},
    {query="Move.allowed", args={3,6}},
}, 0)
assert(checks.revision == 0 and #checks == 3)
assert(checks[1].reason == "Move.check.occupancy")
assert(checks[2].reason == "Move.check.adjacent")
assert(checks[3].reason == checks[1].reason)
```

Each row corresponds to the input at that index, including duplicate proposals. Lua's `probe` collects detailed reports in batches of up to 128 candidates. Use `viability` for one native batch when you only need a mask and waiting or invalid flags. Omitting the revision first reads the session revision. A stale revision or invalid actor fails the whole request. Keep results scoped to the session branch, revision, viewer and exact inputs.

| Status | ok | Meaning |
| --- | --- | --- |
| allowed | true | Command would complete now, or boolean query returned true. A successful retraction has `takeback=true`. |
| waiting | true | Command would open a request. Its eventual outcome depends on subsequent play. |
| blocked | false | A guard or denial refused the input, or the query returned false. Plain false may have no reason. |
| invalid | false | Candidate cannot execute, for example an expired reference, wrong entry kind, wrong arity or invalid arithmetic. Do not render this as a game rule. |

Use a **query** for the supplied proposal against current rules. Use a **command** to include entry costs, amendments, reactions and pauses. A legal Move.allowed can still be redirected or refused by Step. Every command runs in an independent rollback transaction. No preview spends a grant, advances the random stream, leaves a request or commits a journal entry. A fork is useful when the host needs the resulting state or wants to continue a hypothetical sequence.

## Author the signal with the rule

For a rulebook action, add the optional parameter to its existing requirement.

```lua
{"occupancy", permission="EnterSpot", parameter="to"}
```

This assigns the same reason key to Move.check.occupancy on execution and inspection. In a hand-written program use `a.guard(condition, "occupied", "to")`. The optional parameter must name a scalar argument of the current definition. In a boolean query, `a.test(condition, "occupied", "to")` returns the boolean unchanged. A false query reports the first failed test in its own body. Nested predicates do not independently assign a reason to their caller. Use test on decisive requirements, since an alternative can legitimately fail on the way to a different decision.

## Publish only intended player feedback

The [viewer endpoint](../lua/viewer.lua) evaluates command candidates in a single batch and caches detached snapshots by revision. The trusted surface may publish a mapping keyed by command, rejecting operation and reason.

```lua
surface.feedback = {Step={Move={["Move.check.occupancy"]="occupied"}}}
```

Allowed routes remain in `snapshot.routes`. A mapped refusal adds `{name="Step",data=...,reason="occupied"}` to `snapshot.blocked`. The data comes from the surface's public candidate data. It must already be safe to show even when the action fails. Blocked rows have no route. Unmapped reasons, internal arguments, operation names and effective values remain private. Surfaces without a policy omit blocked rows. Both route presence and refusals can reveal information, so audit candidates and mappings for the intended audience.

For board state, `s:project_many(actor, fields)` accepts ordered `{entity=id,field=key}` rows and returns values at the same indices. Iterate the original requests. Unavailable values are nil, which can leave holes in the result. The viewer groups declared fields and collection member reads into one call. Membership queries, custom descriptions and list expansion can make additional calls.

## C contract and cost

- `st_try_submit` and `st_try_answer` return 1 for a processed decision. Inspect `st_verdict.status` before using the result. ST_BLOCKED has a zero result and no commit. On API failure the function returns 0 and the caller reads `st_error()`. Legacy `st_submit` and `st_answer` still return 0 on rejection.
- `st_probe` accepts one array of st_candidate records and fills an equally sized st_verdict array. Set query to 0 for command or interrupt and 1 for a boolean query. Strings are borrowed from the session catalog. Parameter values are meaningful only when parameter is present.
- `st_project_many` fills visible and value in a caller-owned array of st_field_read. It uses the same policy as st_project. Only trusted hosts receive native results. Projected list handles still require expansion before delivery.
- Sessions allow one caller at a time. Read-only queries borrow state and remove temporary evidence and lists on exit. Command probes undo touched fields and index entries, restore control state and discard tentative journal entries. Each candidate runs its own rules. History scans and takeback reconstruction can still scale with match length.

## Committed interventions

A direct veto returns `nil,reason,signal` from Lua submission or answer. The signal has `status="vetoed"`, `committed=true`, the operation and the source identity. Refresh the revision even though the proposed Action stopped. The C decision calls return `ST_VETOED` and a zero result. The legacy C submit calls treat a committed input as success. Use the decision calls to distinguish these outcomes.

Probes report `vetoed` without committing. A viability mask sets `mask.vetoed[i]` and leaves the successful path false. Viewers can submit that legal attempt. A surface can map the reason to a public `outcome` on the advertised route, preview and submission receipt. Raw source identities remain private. The [native-facing test](../tests/features/intervention/proposals/veto.lua) covers restored answers, rollback and progress observers.

## Trusted diagnostics

Check the input result and the effect outcome separately. For example, a player can submit a valid answer after its target has left play. If the rulebook defines a fallback, the answer can commit with an availability report. The game decides whether to refund a cost or skip an effect. A storage conflict instead rolls back the input and leaves a report outside the journal.

```lua
local result,reason,verdict=s:submit(actor,command,args,revision)
local report=s:diagnostic()
if report and report.code=="membership.conflict" then
    inspect(report.constraint,report.subject,report.owner,report.current,
            report.proposed_owner,report.proposed)
end
```

A caught denial rolls back diagnostic reports from the inner attempt together with its provisional changes. The caller retains its earlier reports and the journal retains the denial.

Lua retains up to eight reports for the most recent submitted input, newest first. Use `s:diagnostic(1)` for the previous report within that input. Probes return each candidate's latest report as `row.diagnostic` and leave the session reports untouched. For a construction or restore failure, read `Session.last_diagnostic(library)` before another native call. C callers use `st_diagnostic_at(offset,&out)` on the calling thread before the next API call. The struct owns its strings, which are truncated to fit the buffers in the [header](../include/strata.h). The numeric attempt ID is local to the thread. Zero indicates no live attempt. For a previously committed origin, `work` is an event handle that can be passed directly to `s:position` and `s:work_state`. Otherwise it is zero.

| Code | Meaning |
| --- | --- |
| `compile.unknown_definition`, `compile.unknown_field`, `compile.unknown_route` | The catalog lacks the referenced declaration, field or dispatch family. Inspect `constraint` and the referring `operation`. |
| `compile.private_operation`, `compile.missing_body` | An Ability calls a private operation, or a declared callable has no implementation. |
| `compile.invalid`, `compile.authoring` | A declaration or instruction failed admission, or the Lua checker could not construct the declarations. See [verification](lua.md#check-a-rulebook-or-ability-package). |
| `input.stale`, `input.request`, `input.not_offered` | The request remains unchanged. |
| `rule.refused` | The operation refused the input. Parameter and requested and effective values are supplied when the rule names a parameter. |
| `choice.empty`, `choice.bounds`, `choice.insufficient`, `choice.invalidated` | The choice cannot proceed as requested. Inspect the chooser, minimum, eligible count, policy and outcome. |
| `requirement.unavailable` | A declared requirement failed. An enclosing void Ability may settle the failure. |
| `membership.conflict`, `membership.missing`, `membership.capacity`, `membership.attached`, `membership.retired`, `batch.duplicate` | Storage rejected a change. The subject, group, affected fields, owners and batch flag identify the violated constraint. |
| `execution.failed` | An unhandled execution error reached the boundary. |
| `route.failed` | A bound viewer's advertised command failed at the same revision. Inspect `cause` on the trusted session. |

### Progress evidence

A host with a complete release model can install `s:watch_progress(observe)`. The observer reads the session and returns evidence for the current revision or nil. Strata checks it on attachment, after submit and answer including rejection, and on restore. Forks, probes and previews run without this observer. Remove the observer with `s:watch_progress(nil)`.

Report a nonterminal state with `revision`, `terminal=false`, and counts for outstanding automatic work (`automatic`), external wake-ups (`wakeups`) and viable transitions (`viable`). Zero in all three counts warrants `progress.suspected`. Set `complete=true` only when the counts cover all ways to proceed, including interrupts, refresh, cancellation and fallback.

* A mandatory continuation also requires `mandatory=true`, the outstanding `request` ID and its `chooser` for `progress.continuation_stalled`.
* A complete session assessment requires `allActors=true` for `progress.session_stalled`.
* Observer errors produce `progress.observer_failed`. The engine preserves the input verdict and performs no automatic recovery.

See the [progress tests](../tests/features/authoring/analysis/progress.lua) and [restored selection tests](../tests/features/payment/settlement/commitment.lua). Keep trusted diagnostics private. The bound viewer only publishes explicitly mapped reasons.

### Exploration results

Use `local result = s:explore(model, limits)` on an opening position, a live match or a restored checkpoint. See [how to supply a model](handbook/testing.md#explore-reachable-positions). Each command has `actor`, `command` and optional ordered `args`. The model runs on a fork. Keep any host logic in the model free of side effects.

The search visits positions in breadth-first order. By default, paths to the same board stay separate because their histories can differ. Supply `limits.key(branch)` only when the game can identify equivalent positions with a number or string. Each accepted command, committed intervention, answer or decline advances a path by one input. The default limits are `depth=4`, `states=128` and `inputs=1024`. At the depth boundary the checker still tests whether any input can succeed. It discards further positions.

- `states` counts examined positions. `attempts` counts inputs tried, including refusals.
- `truncated` means a limit left positions or inputs unexplored. `incomplete` means at least one examined position lacked complete evidence. A partial set of answers cannot establish a mandatory stall.
- Each entry of `findings` has a trusted `report` and a `path` of commands, answers or declines. `limits.onFinding(item)` receives the same entry. The [progress classifier](#progress-evidence) supplies the stall code. A refused input can supply the underlying cause. Faults include the failing input in the path.

- `external` is true when the model reports automatic work or a wakeup outside this search. `exhaustive` requires complete evidence, no external transitions and no truncation. This conclusion is relative to the supplied commands, actor coverage and equivalence key.
- `limits.requireTerminal=true` checks every visited position for a path to a terminal state after exhaustive exploration. [The finite model test](../tests/features/authoring/analysis/finite_exploration.lua) checks a closed loop, the same loop with an exit and an incomplete run.

Treat these paths as developer evidence. They can contain hidden arguments. The engine leaves the starting match, its diagnostics and its progress observer alone.
