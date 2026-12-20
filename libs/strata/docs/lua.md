# Lua session reference

[Documentation](README.md) / Lua host · [C API](api.md)

Use these calls in a **trusted host** running LuaJIT. A player client should use a [bound endpoint](players.md). For the functions used to *declare* a game, see [the rulebook guide](rulebook.md) and [instruction reference](api.md#instructions).

The method tables apply to any rulebook. In the snippets, `game` is your rulebook, `actor` is the player selected by your host, and `command` and `args` specify a command and its arguments. See [a complete runnable example](start.md) to try these calls in sequence.

[Open](#open-a-session) · [Probe](#check-a-proposal) · [Submit and answer](#submit-and-answer) · [Read state](#read-state) · [History](#inspect-history) · [Restore](#branch-and-restore)

## Check a rulebook or Ability package

```lua
local Session = require("lua.strata")
local C = require("lua.standard.content")
local function report(issue)
    print(issue.code, issue.message)
    if issue.hint then print(issue.hint) end
end
local valid, errors, warnings = Session.check(libraryPath, game, report, report)
local ready, problems, advice = C.check(libraryPath, game, abilities, report, report)
```

Use `Session.check` for a complete game. Use `C.check` to install and check an Ability or list of Abilities against a game without editing the original. Both accept the [same builders as the verifier](handbook/testing.md#verify-the-rulebook-before-play). Pass a builder to include errors raised while constructing the declarations.

Each call returns a success flag, a list of errors and a list of [logic warnings](handbook/testing.md#interpret-logic-warnings). The last two arguments are optional callbacks for errors and warnings respectively. The example sends both to the same function. Each callback runs once per finding after native resources are released.

Analysis runs only after successful verification. Warnings carry `severity="warning"` and `stage="analysis"`. They leave the success flag true. See [analysis tests](../tests/features/authoring/analysis/analysis.lua). A successful check opens and closes a temporary session to verify the initial state. It plays no commands. `Session.open` uses the same admission path and raises the first failure.

A failure during setup or signature registration stops the check. Once signatures are available, each independent body and attached rule can report its first error. Fix those and run again to reach any remaining errors and initial state checks. An error in a Lua builder can occur before a program exists. If an expansion builder fails, `unpublished` lists any absent names it looked up, including optional lookups.

Read `code`, `message` and any `hint`. For a program error, `operation` names the program and `instruction` gives the one-based position in the lowered program when available. `opcode` and `operand` identify the instruction and its name. `constraint` names the unresolved dependency when applicable. Generated action checks also carry `action`, `requirement` and any named `parameter`. See [diagnostic codes](decisions.md#trusted-diagnostics) and the [verification tests](../tests/features/authoring/content/verification.lua).

For a failure tied to a registered use, `application` has the same shape as on an occurrence. It carries the qualified `owner` and `definition`, the authored `site`, its `role` and any `parent`. A linked call can supply the exact `argument` path. The ordered position in a site such as `steps.2` is independent of the native instruction number. Primitive instructions can carry a setup reference to a site without becoming executable calls.

- `phase` locates the failing step within compilation. `cause` keeps the reason before the site was added. A checked input can supply `parameter`.
- `callers` lists enclosing applications from nearest to outermost when an inner builder fails. A duplicate site or competing output binding supplies the previous claim as `conflict`. See [application checks](../tests/features/authoring/composition/contract_applications.lua).
- A fragment without a linked site can omit `application`. Direct Lua composition errors can be report tables. Use `tostring(problem)` for display or the check callback for structured tooling. Keep these details with the trusted host.

## Open a session

```lua
local Session = require("lua.strata")
local s = Session.open(libraryPath, game)
assert(s:revision() == 0)
```

The first argument to `Session.open` is the shared library path. The second is a table containing `entities`, `fields` and `definitions`, with optional `seed`, `expose`, `rules`, `routes` and `records`. Opening compiles and checks the game. Changes to the Lua table after opening do not edit a running session.

**Calling conventions**

- Use a dot for `Session.open` and a colon for instance methods such as `s:query(...)`.
- Submit, probe and query calls accept positional arguments in declaration order or a table keyed by the declared parameter names. Omit the arguments for a call with no inputs. Pass `{}` when supplying a revision after an empty argument list. Lists returned to Lua are one-based arrays.
- Use strings for name-based calls. If you supply a declaration handle, a program with a different installed owner is rejected before execution. [The same check applies after recovery](../tests/features/authoring/actions/contract_action_identity.lua).
- Scalar booleans arrive as integers. Compare to `1` or `0`. In Lua, both numbers are truthy.
- Setup, read and conversion errors can raise Lua errors. Use `pcall` when handling these at an application boundary. Submit and answer also have the result convention below.

## Check a proposal

```lua
local checks = s:probe(actor, {{command=command, args=args}}, s:revision())
local verdict = checks[1]
if verdict.ok then print("Available at revision", checks.revision) end
```

For a definition with parameters `target:ref amount:int`, you can pass `args={amount=3, target=unit}`. Strata applies the declared order for both the probe and submission. Misspelled or missing names produce errors before the command runs. Use one argument form per call.

Each candidate has either `command` or `query`, with optional `args`. A probe query must return a boolean. Candidates are independent and see the same revision. An invalid actor or stale batch revision fails the batch.

| Call | Result |
| --- | --- |
| `s:probe(actor, candidates, revision)` | Array in input order with `status`, `ok`, and any rule feedback or `diagnostic`. The array itself has `revision`. |
| `s:viability(actor, candidates, revision)` | Boolean array with `revision` and sparse `waiting` and `invalid` tables keyed by candidate index. |
| `s:lookup_stats()` | Counters for the current revision including `evaluated`, `reused` and `retained`. |
| `s:clear_lookups()` | Clears cached results and counters. Game state stays intact. |

`allowed` and `waiting` have `ok=true`. A `blocked` proposal failed a rule or boolean check. An `invalid` proposal could not execute. A check never reserves a result. [Decision details](decisions.md#check-a-set-of-proposals) · [Performance](performance.md)

## Submit and answer

```lua
local value, reason, refusal = s:submit(actor, command, args, checks.revision)
if value == nil then return nil, reason, refusal end
local request = s:pending(actor)
if request then return request end
```

A command can ask a different player to decide. Fetch the request for the intended chooser. When that player responds, call `s:answer(chooser, request, choice)` with their selected value.

| Call | Contract |
| --- | --- |
| `s:revision()` | Number of accepted inputs on this branch. |
| `s:submit(actor, name, args, revision)` | Submit a command, or an interrupt while a request is pending. As with probes, an omitted revision defaults to the current one. Pass the observed revision for delayed input. |
| `s:pending_actor()` | Trusted host only. Returns the chooser of the active request or nil. The verifier uses it to catch a chooser missing from the model. |
| `s:pending(actor)` | Returns nil unless this actor owns the current request. Otherwise returns the trusted request `event` (omitted from player responses), `id`, `revision`, `name`, `min`, `max` and, for a selection, `choices`. |
| `s:answer(actor, request, value)` | Uses the request's ID and revision. Supply an offered value or an integer within the inclusive range. A successful answer can open another request. |
| `s:diagnostic(offset)` | Latest trusted report from the last submission or answer, or nil. Offset 0 is newest. A successful input can carry a handled failure. |
| `s:explore(model,limits)` | Try commands and prompt answers on forks. Returns paths, diagnostics and coverage limits. See [exploration results](decisions.md#exploration-results). |
| `s:watch_progress(observer)` | Installs a host assessment of available transitions. Pass nil to remove it. See [progress evidence](decisions.md#progress-evidence). |
| `Session.last_diagnostic(library)` | Reads the most recent native report for that loaded library on this thread. Useful immediately after failed construction or restore. |

**Interpret the first return value before inspecting the others.**

| Return values | Meaning |
| --- | --- |
| A number, including zero | Input accepted. Zero can mean a void result, a pause or a returned zero. Check pending input for the relevant actors. |
| `nil, reason, refusal` | Rule refusal. Inspect `refusal.operation` and, if present, `parameter`, `requested` and `effective`. |
| `nil, message` | Native call failed. Read the trusted report for a stable code and evidence. |

## Read state

| Call | Result |
| --- | --- |
| `s:query(actor, name, args)` | Read-only result. A list or event list returns a detached array. Scalar queries return their declared scalar value. |
| `s:query_items(actor, name, args)` | Detached array from a list query. |
| `s:filter(actor, source, ...)` | [Find live instances](standard.md#find-things-by-concept) by concept, relation or named selection. Further concepts, relations and [conditions](standard.md#ask-about-a-group-or-its-history) narrow the result. Historical conditions require retained detail. This trusted lookup returns instance IDs and can evaluate a predicate per candidate. |
| `s:entities()` | Detached list of all currently live identities in ascending order, including newly created objects. |
| `s:find(field, value, other, match)` | Trusted live IDs matching one or two scalar fields, in ascending order. For a membership field, supply just the member to find its owners. |
| `s:at(event, entity, fields)` | Read one field by name or symbol, or pass an array of fields for a table keyed by name. Lists become detached arrays. Use `nil` for current state or zero for opening state. |
| `s:get(entity, field, position)` | Trusted field value at the given journal position, including that row. Defaults to the latest position. |
| `s:items(handle)` | Expands a stored list handle to an array. A handle of zero produces an empty array. |
| `s:record_keys(collection)` | Sorted keys from an immutable catalog collection. |
| `s:record(collection, key)` | Detached Lua data for one catalog record. Nested declaration handles read back as qualified IDs such as `Action.Transfer`. The record itself must be a plain table. |
| `s:work(event)` | Pending work identified by its opening event. Includes `name`, `controller`, `depth`, `link` and `args`. |
| `s:project(viewer, entity, field)` | Field value under its visibility rule, or nil when unavailable. |
| `s:project_many(viewer, fields)` | Values at the indices of the supplied `{entity=..., field=...}` rows. Iterate the original requests because hidden values leave holes. |
| `s:projection_kind(name, query)` | Result shape used by the viewer. Pass true for a query, false for a field. Returns `entity`, `event`, `list` or `value`. |

Projected values still use internal handles. The [viewer](players.md) translates them for a recipient. A query's actor parameter gives the game a perspective. Game authors must decide what a query reveals.

## Inspect history

For a game that declares `Taken` with `player:ref amount:int left:int`, a trusted host can read the latest retained fact by name. Strata maps the inputs using the declaration.

```lua
local fact, count = s:latest("Taken")
if fact then
    print(count, fact.inputs.player, fact.inputs.amount, fact.inputs.left)
end
```

Use `s:explain(event)` to follow a retained occurrence to the action that produced it. For example, a host inspecting a completed Credit can read the original amount, the approved amount, the return value and each Earned fact independently.

```lua
local paid = s:latest("Credit")
if paid then
    local trace = s:explain(paid.event)
    print(trace.operation.inputs.amount)
    if trace.admission then print(trace.admission.inputs.amount) end
    print(trace.completion.result)
    for _, id in ipairs(s:outcomes(paid.event, "Earned")) do
        print(s:occurrence(id).inputs.amount)
    end
end
```

A proposal records `admitted` after entry checks and before interventions. Its opening keeps the request. The admission and completion each carry the effective inputs. A paused proposal can have admission alone. A committed veto keeps its source and reason in `trace.failure`. An unavailable operation may already have made changes. Explaining a failure in an after rule can show both the completed body and the later failure. A denied atomic attempt keeps the attempt and its denial alone. A blocked input rolls back, so use its returned signal. Plain procedures have no implicit admission record.

Use `s:occurrence(event)` for a particular event, including one returned by `s:events` or `s:context`. Pass its `event` directly to `s:at` for the state at that point. Journal positions can change during retirement. The lower-level row and conversion calls below are intended for inspection tools.

| Call | Result |
| --- | --- |
| `s:latest(name, through)` | Newest retained fact or completion and total matching count through an optional inclusive event. Returns `nil, 0` for no matches. |
| `s:occurrence(event, expected)` | Detached event with `event`, `kind`, `name`, `actor`, `revision` and optional parent event. Declared operations expose named `inputs` and non-void finishes expose `result`. Lists become arrays. Writes expose `subject`, `before` and `after`. Amendments expose `parameter`, `before` and `after`. Parent and reference links are stable events. A foreign declaration, unexpected operation or expired payload raises an error. |
| `s:explain(event, expected)` | Detached occurrence, context, work and enclosing calls. The nearest action (otherwise the nearest invocation) supplies `operation`, `amendments`, `admission`, `effects`, `completion` and `failure` where recorded. Reads the invocation to its finish, failure or current pause. An expired parent payload sets `expired`. |
| `s:consequences(operation)` | Trusted inspection of possible synchronous calls and publications across scopes. Each edge has `owner`, `target`, `instruction` and optional `after`. The endpoints and an occurrence’s `program` use the same primary declaration when present and the exact executable name otherwise. May include private names. |
| `s:produces(operation)` | Sorted public fact names possible during a command or procedure. Accepts a name or declared symbol. Reads the frozen catalog without playing the operation. |
| `s:outcomes(completion, name, distinct)` | Ordered retained fact or helper completion handles owned by this completed action. Optionally keep the first per scalar argument. Nested actions, interrupts and the action’s own after rules are outside the selection. |
| `s:inputsAt(event, expected)` | Low-level named inputs, operation name and symbol ID if available. Collection values remain handles. |
| `s:field_retention(name)`, `s:storage()` | Inspect [field indexes and storage counts](performance.md#track-field-history-and-temporary-collections). |
| `s:retention()` | Frozen [history plan](performance.md#choose-a-history-policy) by definition, including its readers, reductions and payload lifetime. |
| `s:shared_rows()` | Number of journal rows on pages still shared with another session. |
| `s:size()` | Number of retained journal rows. Re-resolve positions from event handles after a checkpoint. |
| `s:entry(position)` | Detached row with operation name, kind, revision, parent, evidence reference, actor, subject, arguments and before/after values. Positions start at 1. |
| `s:event(position)` | Converts a position to an opaque event handle. Defaults to the latest row. |
| `s:position(event)` | Converts an event to its row position. Zero denotes the opening boundary in both directions. |
| `s:recent(names, limit, through)` | Return the last `limit` matching handles in chronological order and the total count through the inclusive event handle (default current). Repeated names count once. Use 0 for count only. The Lua window accepts up to 65,536 entries even when the total is larger. |
| `s:events(name, since, through, by, value)` | Optionally narrow by a scalar argument and its value. Matching facts or completions after `since` through `through`, both event handles. Defaults to the whole journal. |
| `s:packet_of(event)` | Opening of the nearest retained [authored packet](symbols.md#packet-identity), or zero. |
| `s:context(event)` | Packet opening (`packet`), enclosing resolution (`work`), action, chain, their finish events, publication, ordinal and group count. Each absent handle is zero. |
| `s:group_member(group, ordinal)` | Event handle of a fact in a publication, by one-based ordinal. |

For the distinction between opening rows, completions and publications, see [grouped facts](rulebook.md#actions-chains-and-grouped-facts).

## Branch and restore

| Call | When to use it |
| --- | --- |
| `s:fork()` | Explore a different next action on a separate session. |
| `s:save()` | Get a binary checkpoint including any pending requests. Store it with the corresponding rulebook version. |
| `s:save_to(write)` | Send binary blocks of at most 64 KiB to a writer. Return true from the writer after each successful transfer. The method returns the total bytes written. |
| `s:restore_from(read,n)` | Restore exactly `n` trusted bytes. For each call to `read(count)`, return a string of exactly that length. No new session is returned on failure. |
| `s:restore(bytes)` | Create a separate session from trusted bytes using the same catalog. Rebind player endpoints to the new session. |
| `s:replay(omit)` | Rebuild a separate session from accepted inputs. Omit the argument for full replay. The engine compares the rebuilt checkpoint checksum with the source and rejects a divergence. A one-based integer revision skips that input and can invalidate later dependencies. |

Keep event handles, list handles, requests and viewer routes with the session that issued them. See [checkpoint compatibility](api.md#host-calls) and [limits](api.md#limits).
