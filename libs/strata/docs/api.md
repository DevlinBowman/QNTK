# Authoring and host contract

[Documentation](README.md) · [C walkthrough](native.md) · [Lua methods](lua.md) · [Player messages](players.md)

[The C header](../include/strata.h) is shared by [native clients](../tests/contract.c) and [LuaJIT](../lua/strata.lua). The ABI is experimental. Use one caller at a time per handle. Read the thread-local `st_error()` immediately after failure. Constructors return null and status calls return zero on failure. Copy borrowed strings before mutating or releasing their owner.

For named Lua calls, game concepts, permissions and a runnable Ability, start with [Publishing a game API](rulebook.md).

## Catalog

1. Create a game with `st_create`. Define fields with defaults, register positive entity IDs, then seed overrides. Configure a deterministic seed with `st_options`. Declare field visibility with `st_expose`. Unlisted fields are private.
2. Declare every signature before attaching programs. Names use ASCII letters, digits, underscores and dots. A signature such as `target:ref amount:int` gives the exact positional order. Types are signed 32-bit `int`, `bool` (0 or 1), `ref`, `optional_ref`, persistent `id`, opaque `event` and ordered reference `list`. List handle zero denotes empty. Results may also be `void`.
3. Call `st_export(game,name)` for each trusted procedure or query that Abilities may call. The default is private. Pair `st_is_exported(game,name,&flag)` with `st_describe` to enumerate the public vocabulary. Attach programs with `st_program`. Give each callable one body named after itself. Attach uniquely named before and after rules in evaluation order. Facts only accept after rules. Queries accept read-only before rules that may amend the query's local arguments. They cannot suspend or run after rules.
4. Open with `st_open`. The session owns an independent frozen catalog. The game handle may be destroyed. Use `st_count` and `st_describe` on the game to enumerate signatures alphabetically from index zero. Close each session with `st_close`.

A query or procedure can forbid synchronous re-entry. Call `st_nonrecursive(game,name)` once after declaring it and before attaching its body. In a Lua definition the equivalent is `nonrecursive=true`. The [standard action builder](standard.md) supplies this automatically for its admission query, completion query and trial procedure. The check follows even conditional references to known targets. `st_open` rejects a cycle through the protected definition with `compile.recursive_call`. A computed route or pending resolution can select a target during play. Actual re-entry then fails with `execution.recursive_call` and rolls back. In both reports `operation` identifies the protected definition and `constraint` names the caller or rule closing the loop.

Use `st_consequences(session, operation, NULL, 0, &count)` to size a trusted inspection of a command or procedure. Read into an array of `st_consequence`. Each row names the immediate owner and target, the one-based instruction index and the after rule name when applicable. Body rows have a null `after`. Strings belong to the session. The traversal follows nested synchronous procedures and fact reactions, retaining repeated call sites and expanding each definition once. Computed dispatch can have several targets at one site. Trial calls, queries, queued work and rewrites do not contribute edges. The graph can contain cycles and private names. Keep it on the development host.

Use `st_produces(session, operation, NULL, 0, &count)` to count the distinct facts a command or procedure can publish within its invocation. Supply a `const char **` buffer to read the names in lexical order. The strings belong to the session. This trusted query includes private facts. The [Lua authoring view](semantics.md#discover-consequences-of-an-action) applies the game's public field declarations.

Use `st_check_paths(session, NULL, 0, &count)` to count advisory findings for a frozen catalog, then supply an array of `st_path_issue` with that capacity. Each call analyzes the catalog without playing a command. Copy strings before closing the session. The [native example](../tests/paths.c) checks the buffer contract.

| Finding | Meaning |
| --- | --- |
| `ST_MISSING_ROUTE_KEY` | The body or rule in `operation` uses an unregistered literal `key` in the family named by `constraint`. |
| `ST_UNREACHABLE_ABILITY` | No command or interrupt reaches the Ability named by `operation`. |
| `ST_UNRANKED_WORK` | The ranking query in `operation` omits the pending operation in `constraint`. The body or rule in `via` can schedule it. |
| `ST_QUERY_CYCLE_EDGE` | A query calls another on a cycle. Read consecutive `operation` → `constraint` rows until the callee equals the first caller. Each edge counts as one row. |

Cycle warnings include all queries, even those without a command. They follow unconditional query calls and literal routes before a possible exit. The other checks consider the entire rulebook, including branches that depend on live state. They follow only the selected target for a literal route key and every alternative for a computed key. Lua’s `Session.check` presents the declaring policy name for a generated ranking query.

On a failed `st_program`, read `st_diagnostic_at(0,&report)` before attaching the next program. A [compile report](decisions.md#trusted-diagnostics) identifies the body or rule in `operation`, the dependency in `constraint` when known and the one-based instruction number when available. A rejected program remains unattached. The host can correct it and retry against the same declarations.

| Kind | Entry |
| --- | --- |
| command | Submitted when no request is awaiting a reply. Also callable by admitted game code. |
| interrupt | Submitted while a request is pending. Its body can read or transfer the chooser. |
| procedure | Internal call, synchronous attempt, repeat or queued invocation. |
| query | Read-only program, usable from other programs and directly via scalar host queries. |
| ability | Restricted body invoked or queued by trusted game code. Direct submission and attached rules are rejected. Only exported queries and procedures are callable. See the [permitted instructions](../src/catalog/ability.cpp). |
| fact | Typed publication with no body or result. |

After declaration, use `st_scope(game,name,"action")` or `st_scope(game,name,"chain")` once on a trusted procedure or command to identify its gameplay role. An ability is always a chain. This annotation grants no extra access. The fingerprint includes these roles. Start a fresh session when changing them or updating a catalog that previously used unmarked abilities or interrupts.

## History policy

Before opening a session, call `st_history(game, option, name, value)` once per setting. Use `mode` with `inspection`, `replay` or `gameplay` as the name and an empty value. Each `root` names a permitted host entry point with an empty value. Pair `begin` and `end` on the same period name with opening and closing facts as values. For `retain` and `limit`, pass the definition name and the lifetime. Only `retain` accepts `match`. See [history policy](performance.md#choose-a-history-policy) for the guarantees.

Compact sessions index historical fields read by the rules and add host-only fields on first historical read. They release unpublished temporary collections at settlement. Inspection indexes every field and keeps all collections. Optional overrides take an empty value. Use `field` to prepare a named field in advance or `collections` with `all` or `published` as the name. `st_field_retention` reports whether a field has a reconstruction index and a change index. `st_storage` fills `st_storage_info` with [collection and evidence counts](performance.md#track-field-history-and-temporary-collections).

Read indexes from zero through `st_retention_count(session) - 1` with `st_retention_at`. The result borrows strings from the frozen catalog. `st_shared_rows` counts shared journal rows. The native `measure` instruction names a source and encodes `method|key|amount|opening|closing` in its member. Use `count`, `sum` or `any`. Empty fields preserve the separators. Only `sum` accepts an integer amount field. A key consumes a matching scalar operand. The output is an integer or, for `any`, a boolean.

## Optional entity references

Use `part:optional_ref` for an input that may be absent. The positional host API represents absence with zero. Any supplied entity must pass the same liveness check as a `ref`. A queued argument keeps that entity live until the work releases it. Viewers translate a present value as an entity and omit an absent value.

In Lua, use `a.no_ref()` for absence and `a.some_ref(entity)` to lift a required reference. Use `a.ref_items(value)` for an empty or singleton list. Direct field access on an optional argument fails compilation. A normal `ref` still rejects zero. See the [lifetime and replay checks](../tests/features/authoring/inputs/optional_references.lua).

## Typed dispatch

A native ranked selection query registers each eligible procedure or Ability with `st_rank(game,query,operation,tier)` after signatures and before the query body. Tiers are positive and smaller values go first. The `ranked_work` instruction consumes an exclusive lower event boundary and returns the selected work event, or zero when empty. Set `value` to 0 for oldest or 1 for newest. Its `name` supplies the refusal for unranked work. A rank change alters the catalog fingerprint.

After declaring targets and before compiling callers, register each alternative with `st_route(game,family,key,definition)`. The Lua equivalent is a `routes` array of `D.route(family,key,definition)`. A family has one kind, result type and ordered named signature. Procedure, ability and query families are supported. Unknown targets, duplicate integer keys and incompatible alternatives fail admission.

| Instruction | Inputs in push order | Result |
| --- | --- | --- |
| `routed` | integer key | Whether the family contains that key |
| `dispatch` | key, declared arguments | Selected target's result |
| `enqueue_by` | key, controller ref, declared arguments | Pending work event with a fixed concrete target |

The family goes in the instruction name. These operations belong to trusted programs. A query can dispatch only to queries. Missing keys abort the input unless the rule checked `routed` first. Catalog fingerprints include all alternatives. See the [C caller](../tests/contract.c), [reaction test](../tests/features/timing/reactions/dispatch.lua).

## Membership fields

After `st_field` and before compiling programs, call `st_membership(game,field,exclusive,capacity)` on an ordered list field. Use an empty string for sharing or an identifier for a mutual exclusion group across all owners and registered fields with that group. Capacity is 0 through 65,536, with zero using the list limit. Members must be distinct live references. Both incoming and outgoing links prevent retirement until detached. A batch releases outgoing claims before installing incoming ones. Ordinary lists retain their existing sequence semantics.

A false-default boolean declared with `st_claim(game,field,group)` contributes one self-claim while true. `st_require_membership(game,flag,group)` requires exactly one claim while the subject's false-default flag is true. For example, a card game can use `{"arena","bool",false,claim="CardZone"}` and `{"physical","bool",false,requires="CardZone"}`. The group must have a claimant. All ordinary writes and batches use the same inverse index. Batch transfers validate the final state. Admission and restore rebuild the index. See [native location checks](../tests/features/space/grid/location_contract.lua).

The [standard library](standard.md) supplies typed actions, game predicates and projection checks. The [C test](../tests/catalog.c) registers the structural guarantee directly. Rulebook code can use the following instructions with the registered field in the name slot.

| Instruction | Inputs in push order | Result |
| --- | --- | --- |
| `has_member` | owner ref, member ref | Boolean for this exact edge |
| `owners` | member ref | List of owners in ascending identity order |
| `assigned` | member ref | Boolean for any claim in the field's exclusion group. Requires an exclusive field. |

## Prepared records

The trusted builder can supply `records={Collection={id=plainTable}}` alongside programs. `D.compose` rejects duplicate rows. C callers use `st_define_record` with an array of `st_node`. The implicit root is a table. Each parent is zero for the root or the one-based index of an earlier table. Use a string key or a null key and signed numeric index. Values can be nested tables, text, signed 32-bit integers and booleans. Duplicate keys and malformed parent links fail admission. Lua accepts plain tables up to 64 levels deep. Rows are limited to 65,536 nodes. Strings exclude embedded NUL.

A catalog row is inert even in the `Takeback` collection. C hosts register executable scopes with `st_define_takeback(game, id, nodes, count)` after the referenced fields and signatures and before the commands that use them. Use the same tree encoding with `commands` and `facts` mapping names to true and `fields` and `orders` mapping field names to one-based subject positions. Registration validates the scope and publishes its inspection row together. A duplicate row or invalid declaration leaves the existing catalog unchanged.

`st_record_keys` enumerates IDs in sorted order. Pass a null output array to measure. `st_record` returns a borrowed immutable buffer valid for the session lifetime. Lua returns detached copies through `session:record_keys` and `session:record`. Forks share the catalog. Checkpoints fingerprint the records without embedding a second copy. See the [native record example](../tests/catalog.c).

## Instructions

A direct `call` in a program body may carry a positive caller-local site in `st_code.value`. Zero leaves the call unmarked. With the caller opening retained, the callee's `begin` row reports that site in `st_row.before`. The site has no effect on dispatch, authorization or scope. The Lua linker uses a one-based index into the calling symbol's ordered uses. Read the reference from that same catalog. Rule calls, indirect dispatch and transient callers supply no such site.

Programs are arrays of postfix `st_code`. Put referenced names in `name`, optional argument or field keys in `member` and literal values in `value`. Clear unused fields. Push operands in source order. For example `actor get(credits) int(2) add return` returns the actor's credits plus two. The [Lua builders](../lua/author.lua) handle order and block endings. The [declaration helpers](../lua/standard/definition.lua) append the final return.

| Tokens | Contract |
| --- | --- |
| int, bool, ref | Push a literal. Reference literals identify opening entities. |
| actor, controller, arg, original | Initiator, current work controller, effective parameter or initial parameter. |
| get, set | Read a field from a reference or consume a reference and typed value to write it. |
| let, assign, local | Declare, replace or read a lexical local. Assignment must preserve type. |
| add, sub, mul, div, abs, min, max, lt | Checked integer operations. Division truncates toward zero. |
| between | Push an integer value, lower bound and upper bound. Tests both inclusive bounds with one evaluation of the value. Reversed bounds return false. |
| eq, and, or, not | Compare like types, including lists by contents, or combine booleans. Both binary inputs evaluate. |
| if, end, require | Branch on a boolean, close a block or reject with the supplied message. Guard potentially invalid reads in a branch. On require, member may identify the rejected scalar argument. |
| test | Preserve a boolean in a query. Record the first failed test in the root query for a false probe result. Use name for the reason and optional member for a scalar argument. |
| call, emit, publish, drop, return | Call with ordered arguments, publish a fact without a result (emit) or with its exact event handle (publish), discard a value or finish a body. Return is the last top-level instruction. |
| amend | Replace an effective parameter in a before rule. These rules can inspect, ask, deny and amend. State writes belong in the body or after rules. |
| require_pool | Lua `a.require_pool(chooser,minimum,eligible,reason)` takes two counts after the chooser. Use the distinct eligible count. A shortfall follows the availability path and records the chooser and both counts. |
| report_choice | Lua `a.report_choice(chooser,minimum,eligible,policy)` records a recovery chosen by the rulebook. The standard selection builder requires an `unavailable` body and accepts a `policy` name for that body. |
| finish_abilities | Trusted Lua rules can call `a.finish_abilities()` to finish active void Ability bodies successfully when control returns to them. Current procedures and their cleanup run to completion. The instruction preserves normal finish records, leaves typed return values and queued work alone, and cannot reach outside the current execution or atomic attempt. [Tests](../tests/features/timing/execution/finish_abilities.lua) cover suspension, replay and access control. |
| available | Lua `a.require_available(condition,reason,parameter)` ends the nearest void Ability at an impossible step and resumes its caller. Prior writes remain committed if the enclosing input succeeds. Use it before the affected mutation. The journal records `unavailable` with the failed operation, reason and Ability opening reference. Outside a void Ability or inside an atomic attempt it rejects the input. |
| permits | `a.permits(procedure, ...)` tests a synchronous procedure with the caller's current state. Returns true on success and false on refusal. Both paths roll back the trial, including random draws, queued work and history. Suspension and execution errors fail the enclosing evaluation. |
| attempt, deny | Attempt a synchronous procedure, returning success as a boolean. Explicit denial restores the checkpoint and records its reason. Suspension and structural errors reject the enclosing input. |
| mandatory, end | A trusted `a.mandatory(steps)` blocks an unavailable operation from skipping cleanup by unwinding to an outer Ability. The input rolls back when that would happen. A nested Ability can still fail locally. |
| atomic, end | A trusted `a.atomic(steps)` adds a suspension barrier to a mandatory scope. If an instruction or callee would wait for input, the current submission rolls back. Forced answers that complete synchronously are allowed. |
| exclusive, end | A trusted `a.exclusive(steps)` prevents ordinary interruption of a decision in this block or its callees. Query `protected_choice` while suspended. |
| stabilize, end | Push a positive pass limit before the block. Leave a boolean continuation on the stack at its end. Another required pass beyond the limit rejects the input. |
| publication, end | Collect ordered emit instructions and return an event for the whole group, or zero when empty. Allow local computations, guards, queries, iteration and branches. Reject nested groups, publish expressions, writes, prompts and effectful calls. Index every member before running its after rules. See [timing and examples](rulebook.md#actions-chains-and-grouped-facts). |
| batch, end | Stage field writes against one baseline. Duplicate addresses reject the input. No side-effecting calls within the block. |
| create, retire, live | Allocate a fresh reference, remove an entity or check whether a reference remains live. A chooser, live choose candidate, linked subject, work controller or direct queued ref must remain live. Use id for a historical dependency. |
| id, exists, recover | Freeze an identity, test it or convert it back to a reference only while live. |
| lookup | Consume a scalar equal to the type of the field in name. Return the live references with that exact value in ascending ID order. See [index costs and memoization](performance.md). |
| lookup_pair | Set name and member to two scalar fields. Push their matching values in that order. Lua uses `a.lookup_pair(field,value,other,match)`. Intersect both indexes in ascending live ID order. |
| changed | Set name to a field and push a lower event bound. Lua uses `a.changed(field,since)`. Return each still-live identity once in first-change order after that boundary. Only observed fields get an index. Equal writes, including equal list contents, contribute nothing. A change followed by a reversal still counts. Batch writes take effect together in canonical address order. |
| created_since, retired_since | Push an event boundary. `a.created_since(since)` lists identities created after it that are still live. `a.retired_since(since)` lists identities live at the boundary that have since retired. Both return ascending ID order. An entity born and retired inside the window appears in neither. Use `a.at(since, member, field)` to read a departed member's former assignment. |
| entities, empty | All live references in ID order or an empty list. |
| append, erase, contains, count, nth, take | Immutable ordered lists. Erase removes the first matching item. Indices start at one. Take returns up to the requested prefix length. |
| unique | Return a list containing the first occurrence of each reference, in input order. |
| unique_by | Lua uses `a.unique_by(items,field)`. Return the first live reference supplied for each distinct scalar field value, in input order. Every input must be live. Default values form a group too. Trusted rules can expose a filtered result through a query. |
| any, end | `a.any(items,key,test)` checks a reference or event list until the first true predicate. Empty input returns false. |
| and_then, end | `a.and_then(condition,test)` evaluates the second read-only boolean expression only when the first is true. |
| flat_refs | `a.flat_refs(items,key,children)` visits ordered child lists. Set member to `distinct` for first-occurrence order with the size limit applied after deduplication. |
| collect_events | `a.collect_events(items,key,steps,events)` runs the steps for each reference or event, then appends that iteration's event list in order. It inherits the enclosing permissions. A suspended loop retains the completed contributions. |
| index_events | `a.index_events(index,items,key,columns)` binds a lexical index over an event list. The body projects a nonempty tuple of scalar expressions once per event under read-only rules. Only group projections may use the binding. |
| group_heads, group_key | `a.group_heads(index)` returns the first event per key in input order. `a.group_key(index,head,column)` reads a frozen, typed key component starting at 1. A supplied head must be a representative of this index. |
| group_members | `a.group_members(index,head,target)` returns all events in the target with the same tuple, in target order. Use the same index twice to read its own group. Missing keys give an empty list. Column counts and types must agree at admission. |
| map_refs | `a.map_refs(items,key,expression)` binds each reference or event to `a.var(key)`. The read-only expression must yield one reference per item. Order and duplicates survive. |
| select_by | `a.select_by(keys,values,ref)` returns the keys whose corresponding value equals the reference. Both lists must have equal lengths. |
| align | `a.align(keys,values,requested)` projects paired references into the requested key order. Repeated requests are valid. Unequal column lengths, duplicate mapping keys or unknown requests reject the operation. See [tests](../tests/features/state/indexes/reference_columns.lua). |
| union | Lua `a.union(left,right)` returns the first occurrence of each identity across both lists in order. |
| scan, end | Push a list. Name the iterator and put an existing accumulator local in member. Each iteration may assign that local and must leave one boolean selecting the current item. Returns the selected list in order. Nested filters stay read-only. |
| each, filter, end | Iterate a frozen list with a named local. A filter supplies a read-only boolean test per element and preserves order. |
| sample, shuffle | Sample an inclusive integer range or permute a list with the session stream. Draws are journaled and transactional. |
| choose, prompt | Consume a chooser and nonempty list or inclusive bounds. Suspend and resume with one offered reference or integer. |
| forced input | Set `member="forced"` on a direct required question or use `a.forced(question)`. A singleton offer or equal integer bounds produce a request and a linked answer in the same revision. The answer records the chooser as actor and `forced` as member. A wider choice still suspends. Combining this policy with `provided` fails compilation. |
| provided, end | Immediately follow a direct question with `provided` and the local name for its answer. The chooser may decline. A supplied answer binds the existing question type inside the block. Declining skips the entire block without creating a value. Lua authors use `a.may(key,question,steps)`. |
| offer, waiting | Like choose, offer returns an id and permits the selected entity to retire. Recheck before recovery. Waiting reports whether any request is suspended. |
| chooser, transfer | Inspect or replace the chooser of the interrupted request. A transfer records the exact request and leaves work control unchanged. |
| request_event, request_work | Interrupt bodies can check the current request event and its explicitly linked work before delegating. The work is zero for an unlinked prompt. Use the optional fourth argument of `offer` or `offer_event` to link pending work. |
| queue, enqueue | Consume the controller followed by procedure or Ability arguments. Enqueue also returns the opening event. |
| queue_revision | Takes no operands. Returns the latest queue edit event or zero. A rewrite or handoff can change this while preserving the pending handle. |
| queued_since | Push a boundary event. Counts active entries opened strictly after that event. |
| queue_removal | Takes no operands. Returns the latest resolution, cancellation or withdrawal event, or zero before any removal. Controller changes leave this value alone. |
| removed_work | Consume a removal event and return the opening event of the entry removed. Zero maps to zero. Other events must be actual removal transitions. Use `a.removed_work(a.queue_removal())` for the latest victim of an inner cancellation or withdrawal. The authorizing occurrence remains available through `work_of`. |
| work_controller | Push a work event and inclusive through event. Returns the historical controller as an identity. Zero through selects the latest state. |
| work_handoff | Same operands. Returns the most recent handoff event at that point, or zero if none. |
| work_position | Push a work handle. Returns its one-based position from the bottom while pending, then its final position at removal. Suspended resolution and later edits keep that recorded value. |
| work_transition | Push a work handle. Returns the transition event from its work state. |
| work_at, has_work | Depth one is the top. Greater than current depth returns zero. Test whether an event still identifies active work. |
| work_is, work_end | Push a work event. `work_is` tests the status in name. `work_end` returns the final receipt event, or zero while the item is pending or resolving. |
| disposition | Mark the current directly resolving procedure as `failed` or `invalidated` using name. The decision is recorded before cleanup and becomes final after the procedure and its after rules return. Direct calls outside a queue have no work to mark. |
| pending_at, matching_at, owner_at | Push the opening event before the other operands of the corresponding top operation. Use the same name and member fields. |
| work_items, empty_events | Produce an immutable `event_list` of pending work or an empty one. For `work_items` the name selects `newest` (default) or `oldest` first. Lua uses `a.work_items("oldest")`. The order of the underlying queue stays fixed. Queries may return these through `st_query_items`. Filter, count and iterate them as events. Entity lists and event lists have distinct types. |
| offer_event | Ask a chooser to select one event from an event list. `st_pending_kind` reports `ST_EVENT_LIST` to the chooser. Recheck eligibility on resumption. |
| copy_pending, copy_cancelled | Same operands as copy_resolved. Require the named state and create independent work with no inherited lifetime link. Cancellation excludes withdrawal, termination and expiry. |
| copy_resolved | Push the original work handle and new controller. Optionally supply the resolved operation in name, a parameter in member and its replacement value on the stack. Returns the new pending work handle. Only successfully resolved work qualifies. |
| copied_from | Push a pending or historical work handle. Returns its immediate source work handle, or zero for an original enqueue. |
| copy_at, retarget_at, rewrite_at, handoff_at, cancel_at, resolve_at | Address a work event first. Copy returns the new event. Other edits preserve sibling order. Missing items reject the input. |
| queued, owner, matching, pending | Inspect depth, top controller, matching procedure or typed top argument. Use matching to guard reads. |
| copy, handoff, retarget, rewrite | Duplicate the top, change its controller, replace a named argument or switch to a compatible definition of the same kind named in member. |
| linked_work | Accept a list of live sources. Return the pending event handles bound to any of them, newest first, each once. Repeated sources do not duplicate matches. |
| linked_source | Read the bound reference of one linked pending event. Requires active, linked work. |
| withdraw_at | Supply the work event and expected source. Remove that exact item and return its former one-based position from the bottom. A different dependency rejects the input. |
| link, linked, withdraw | Bind the top pending item to one live reference. Enumerate bound references newest first, including duplicates. Withdraw the newest match anywhere in the stack, recording its origin and former one-based position from the bottom. |
| resolve, cancel | Pop and invoke the top item, discarding its result, or remove it without invoking. For cancel and cancel_at an empty name records ordinary cancellation. Use `expired` or `terminated` for a deadline or terminal cleanup. |

A retained ordinary `copy` or `copy_at` row carries the inherited lifetime link in `subject`, or zero for an unlinked copy. Restore checks the pending operation, arguments, owner and link against the recorded edits. Catalogs using these instructions have a changed fingerprint. Use the matching engine and catalog for older saves.

Use `a.copy_resolved(work,owner,"Reward","target",newTarget)` to enqueue a fresh occurrence using the definition and arguments recorded at dispatch, including pending rewrites and edits. The optional replacement is applied before validating references. Unchanged reference arguments must still be live. The copy has no source lifetime link. The game decides whether to supply one, who may authorize the copy and how to select targets. `a.copied_from(copy)` and `a.caused_by(event,work)` retain the connection across resolution, restore and replay. [Resolved copy tests](../tests/features/queue/programs/copy_resolved.lua)

### Distinct choices and shared capacity

`a.within_limits(claims)` accepts a nonempty array of `{account=ref,limit=int,amount=int}` claims. The C token `within_limits` sets `value` to the claim count and consumes account, limit and amount for each claim. Within each account the combined amount must fit the smallest stated limit. Negative amounts or limits and totals exceeding signed integer capacity return false. [Shared balances](../tests/features/payment/selection/payment_capacity.lua)

`a.distinct_options(reserved,first,...)` returns the distinct members of the first pool that leave one different subject for each later pool, excluding reserved identities. The C token `distinct_options` sets `value` to the number of pools and consumes the reserved list followed by those pools. The result preserves first-pool order. [Exhaustive comparison](../tests/features/selection/distinct_options.lua)

## Evidence available inside rules

Use type `event` for captured evidence in parameters, fields, locals and results. Field defaults and initial seeds must be zero. In authored expressions use `opening` for that sentinel. An integer literal, arithmetic result or journal position cannot substitute for an event. A host query can only return an event that already exists on the live branch or zero.

For migration, change stored position types and history window bounds, replace integer comparisons with `earlier` and `latest`, and convert host coordinates explicitly. A saved event in the unchanged prefix survives reconstruction. Rebuilt rows receive fresh handles. A surviving command that requires invalidated evidence rejects the rebuild, even if the replacement row has the same name. Dynamic history queries run again against the reconstructed state. See [same-name collisions and omitted inputs](../tests/features/history/corrections/occurrences.lua).

| Tokens | Contract |
| --- | --- |
| seen, last, last_at | Check presence, read the most recent argument or result, or read a subject's field at that occurrence. |
| opening, earlier, latest | Opening boundary, strict chronological comparison of two events, or the later of two events. The boundary precedes every row. |
| cursor, anchor | Event at the journal tail or event of this invocation. Before rules and bodies see their begin row. After rules see the specific fact or finish that triggered them, even during recursion. |
| results, end | Lua `a.results(name,key,caller,through,steps)` freezes direct child completions of an invocation through the upper event bound. Give the C token the callee name and iterator member and push the caller opening or completion followed by the upper bound. The native index excludes nested calls and rule responses. [Direct result tests](../tests/features/outcomes/grouping/results.lua) |
| admitted | A trusted procedure may declare one top-level boundary after its checks. Crossing it records the effective arguments under its invocation. Lua `D.proposal` supplies this boundary. |
| outcomes | Push one action completion. `a.outcomes(fact,completion,distinctField)` returns an immutable `event_list` of matching facts owned by that action, in journal order. The optional member names a scalar fact argument. Keep only the first occurrence of each value when supplied. The underlying window is bounded at 65,536 matching entries before ownership and distinct filtering. Trusted rule code can issue this instruction. Restricted Abilities use [capture](semantics.md#compose-collections-of-outcomes). |
| events, end | Push exclusive lower and inclusive upper event bounds. Set name to the definition and member to the event iterator name. Iterate a frozen, ascending snapshot of up to 65,536 completions or facts. Invalid bounds reject the input. |
| packet_anchor | Read the active packet opening at this point in a command or procedure, or zero outside a packet. This uses the same membership lookup as `packet_of`. The invocation itself remains available through `anchor`. |
| packet_of | Consume an event and return the nearest retained packet opening, including across deferred execution. Zero maps to zero. The trusted equivalents are `st_event_packet` and `s:packet_of(event)`. See [packet identity](symbols.md#packet-identity). |
| work_of | Consume an event and return the opening handle of its nearest enclosing resolution. Nested chains retain that identity. An interrupt, an unrelated event or the opening boundary returns zero. The trusted host equivalents are `st_event_work` and `s:work_of(event)`. |
| action_of, chain_of | Consume an event. Return the nearest matching begin event, or zero. Scope includes the input event itself and stops at a chain or interrupt. |
| group_of, group_size | From a publication or one of its direct facts, return the group event or member count. Return zero for other rows and the opening boundary. |
| group_member | Consume the group event and a one-based integer ordinal. Return the exact fact. Invalid handles, non-groups and out-of-range ordinals fail. |
| publisher | Consume an event and return its initiating actor as a persistent identity. |
| caused_by | Push the observed event then the cause. Test inclusive execution ancestry, following queued resolutions and copies back to their origins. A completion as cause denotes its entire invocation. Reading another event as evidence adds no causal edge. |
| history_through | `a.history_through(name,through)` returns the latest named occurrence at or before an inclusive event boundary, or the opening handle. |
| events_by | `a.events_by(name,member,value,since,through)` returns matching events in chronological order within (since, through]. The key must be scalar. |
| existed | `a.existed(event,subject)` checks whether a reference or identity existed at this point in the journal. |
| count_by | Supply the definition name and parameter member as for history_by. Push the scalar key and an exclusive lower event bound. Returns the number of matches after that bound. The Lua builder defaults the bound to the opening. |
| history_by | Use the definition name and parameter member. Push a matching scalar value and an integer ordinal. Returns the matching fact or completion, newest first, or zero. Only referenced keys get an index. |
| is_event | Check if a handle is a fact or completion of the named definition. Zero is false. |
| history, event_count | Look up a named completion or fact by ordinal (1 is latest, zero result means absent), or count occurrences strictly after an event. |
| event_arg, event_result | Read a named argument at a begin, finish or fact, or read a non-void completion result. Name and row kind are checked. |
| ancestor | From an event, walk parents to the nearest enclosing begin or fact with the named definition. Returns zero if absent. |
| at | Consume an event and reference or identity. Read the field in name at that position. Zero is the opening state. |
| again | Consume the exact named procedure completion. Re-enter with its effective arguments, current controller and current rules. Discard the return value. |
| takeback | [Scoped correction](standard.md#scoped-takeback) of the most recent named command. The declared scope identifies allowed commands, local facts, subject fields and permutation-only lists. The operands are the completion followed by the declared subject references. |
| retract | Consume an earlier named command completion. A fresh void root command can request a terminal rebuild. The target must be a root command completed in one revision. A rebuild can fail if it crosses choices or allocations, invalidates bindings or makes a surviving input illegal. |

For example, `a.history_by("Score","who",id,2)` selects the second-newest Score for that identity. Use `a.is_event("Score",event)` before reading an argument when the handle may refer to another operation. [Index, rollback and restore checks](../tests/features/history/projection/keyed_history.lua)

Lua maps `call` to `invoke`, `local` to `var`, `return` to `finish`, `require` to `guard`, `if` to `when`, `drop` to `discard` and boolean operators to `both`, `either`, `negate`. See [history examples](../tests/features/history/causes/causes.lua).

`a.when(condition, steps)` takes exactly two arguments. A third argument raises an authoring error, including an extra value returned by a step builder. For two mutually exclusive branches, save the condition once with `a.let("allowed", condition)`. Use `a.when(a.var("allowed"), yesSteps)` and `a.when(a.negate(a.var("allowed")), noSteps)` so changes made by the first branch cannot alter the decision.

### Constructor arguments

Public authoring functions with fixed Lua signatures reject surplus arguments, including a trailing `nil`. Their declarations supply the upper bound. Optional inputs remain optional. Generated invokers use the program's declared parameters. Variable-length argument lists require a value at every supplied position.

Lua forwards all results of a call in the last argument position. If `quote()` returns both an amount and its contributors, use `local amount = quote()` before calling `a.let("price", amount)`. Capture both results when both matter. Passing `a.let("price", quote())` now reports the extra value. [Examples and checks](../tests/features/authoring/inputs/contract_author_arguments.lua) cover named content, executable symbols, rulebook adapters and argument lists.

## Composing rules in Lua

[History](../lua/standard/history.lua) and [collections](../lua/standard/collections.lua) share count, sum and distinct reductions. History also returns the first or last matching event, with zero for no match. Filters and values build expressions during setup. For example, a game that declares an `HPLoss` fact with an integer `amount` can sum the losses caused by a single action.

```lua
local a = require("lua.author")
local H = require("lua.standard.history")
local query = H.query("LossCausedBy", "root:event", {
    event = "HPLoss", reduce = "sum",
    where = function(_, pos) return a.caused_by(pos, a.arg("root")) end,
    value = function(field) return field("amount") end,
})
```

- `C.select(name, chooser, items, amount)` returns steps and a selected-list expression. The pool is frozen and deduplicated. Each pick removes its identity. An exact amount requires that many answers. Omitting the amount orders the entire pool and infers the last item. Use a separate lexical block for each selection.
- [Watch](../lua/standard/watch.lua) declares Bind, Revoke, TransferBinding and Expire as internal procedures. Bind captures source, subject, current controller, creation event, strength, uses and scope. Zero uses means unlimited and zero scope means no scheduled expiry. A game chooses which commands can invoke these procedures. Transferring control preserves the source.
- `W.listen` tests a registration before spending it. A final use retires the grant before its reaction runs. The response receives captured source, holder and strength. Register `W.expire_at` after the relevant delivery rules. It skips grants installed during that same publication. Use `W.release` on source or subject departure for grants tied to the presence of a piece.
- [Modifiers](../lua/standard/modifiers.lua) applies declared layers in array order, then grants by ascending identity within each layer. Predicates see the running value. Queries and before amendments are read-only over grants. A procedure can consume a matching grant. An explicit denial inside an attempt restores those charges. Operations include add, multiply, min, max, set and unique list inclusion.

## Host calls

For [diagnostic codes and progress checks](decisions.md#trusted-diagnostics), use `session:diagnostic()` after either a successful or rejected input. Read `st_diagnostic_at(0,&report)` immediately in C. Detailed probes use `st_probe_detailed`.

[Headless legality and projections](decisions.md) covers structured rule rejections, batched command and boolean query checks with `st_probe`, field reads with `st_project_many`, and scoped feedback in the viewer.

- `st_submit` takes the current revision, actor, command and argument array. Provide a result pointer even for void or paused commands, which return value zero. A successful input advances one revision. Inspect `st_pending` for the bound viewer. Use `st_answer` with its request ID and revision. Wrong, stale or out-of-range responses leave state unchanged.
- `st_query` runs a scalar query in isolation. For a list query use `st_query_items` with a null output to measure the element count, then pass an array of that capacity. Lua hosts use `session:query_items(actor,name,args)`. The returned IDs are copied before temporary collections are discarded. `st_fork` makes an independent preview session. `st_project` checks a field's declared audience, either `*`, `self` or a reference field naming the owner. `st_list_item` reads length at index zero and items at 1 through length.
- `st_work_control(session,work,through,out)` and `session:work_control(work[,through])` return the initial controller, controller as of the requested event, latest handoff at that point and handoff count. The Lua fields are `initial`, `controller`, `handoff` and `count`. A request before admission fails. The latest lookup reads one indexed bucket. Earlier queries binary-search only that occurrence’s transfers. The result remains available after removal and retirement. Each copy starts its own history. See the [controller history test](../tests/features/queue/control/work_control.lua).
- `st_pending_requirement(session,viewer)` returns `ST_MUST`, `ST_MAY` or `ST_NO_REQUEST` for a viewer without an offer. Zero signals an API error. For optional input call `st_decline` or `st_try_decline` with the same actor, revision and request identity as an answer. A required decline fails with `input.required`. A successful response records either an `answer` row with one argument or a `decline` row with none. Its parent is the request. The first four request arguments remain chooser, low, high and list. Optional requests append 1.
- `st_pending_work(session,viewer,out)` returns the work explicitly attached to the current offer, or zero when absent or the viewer is not its chooser. Lua exposes this as `session:pending(viewer).work` when present. Player surfaces omit it unless they declare `requestWork=true`, which publishes an opaque work reference.
- `st_work_issue(session, work, ordinal, out)` returns a veto or unavailable event for the exact resolving work, newest first, or zero when absent. Ordinals begin at 1. `session:work_issue(work[, ordinal])` returns nil or a trusted record with `event`, `work`, `kind`, `operation`, `reason` and the enclosing `ability` opening. The sparse index follows resolution ownership, excludes nested jobs and interrupts, and rebuilds from the journal on restore. Check the disposition separately. A recovered issue can belong to a successful job. [Nested examples](../tests/features/outcomes/grouping/loop_outcomes.lua)
- `st_work_state` and `session:work_state(event)` follow an enqueue or copy through admission and resolution. The status is `pending`, `resolving`, `suspended`, `resolved`, `invalidated`, `failed`, `withdrawn`, `cancelled`, `expired` or `terminated`. The returned event handles identify the queue transition, optional disposition decision, terminal completion and the innermost active request. Zero indicates absence. A copied Ability choosing a target remains `pending`. Its resolving parent can be `suspended` on that same request. Compare the request handle with `session:event(offer.id)`. These trusted handles are branch-local. [Work history tests](../tests/features/queue/control/work_history.lua)
- `st_work` and `session:work(event)` inspect a pending instance by binary search. The C caller supplies `st_work_info` and an optional argument buffer. A null buffer measures the count. The returned operation name lives with the catalog. Removing a buried item shifts later vector entries. The `before` field on the resolve, cancel or withdraw transition records the former one-based position from the bottom. See [source lookup and rollback](../tests/features/queue/control/links.lua).
- `st_entities` lists the session’s live identities in ascending order. A null output buffer measures the count.
- `st_find` returns live identities matching a field value, optionally intersected with another scalar match. A membership field returns the owners of a supplied member. Pass a null output buffer to measure the result.
- `st_events_by` narrows `st_events` to one scalar argument value. Trusted host lookups reuse the engine indexes. The first lookup of an unindexed field or argument builds its index from live entities or named occurrences. Writes and rollback maintain the derived index.
- `st_events` reads the named index over an exclusive lower and inclusive upper event. A null buffer measures the count. Lua uses `session:events(name,since,through)` with opening and tail defaults. The same 65,536 occurrence bound applies as in authored event windows.
- `st_outcomes` selects retained facts or helper finishes within one completed action. It uses the same scope and optional distinct argument as the rule instruction. Pass a null buffer for the count. See [inspecting history](lua.md#inspect-history).
- `st_event_packet(session,event,&opening)` follows execution parents and the exact work removed by a resolution, cancellation or withdrawal. A linked call, fact or enqueue can be its own opening. Direct queue instructions carry the same caller-local use index as calls. A copy opens independently. In the trusted native instruction stream, a `packet` block carries its optional site in the instruction name and closes with `end`. It preserves stack values, locals and the caller. A journal row of kind `packet` identifies the owning program in `name` and its application site in `member`. It carries no operation arguments. The Lua compiler reserves `packet` and `end` for lowering. A named marker comes from a verified application. An unlabelled undertaking has an empty `member`.
- `st_event_lineage(session,event,&context,&packet,&work)` returns the same scope data, packet opening and enclosing resolution's work handle together. Lua exposes these through `session:context(event)`.
- `st_event_context(session,event,&context)` returns a trusted `st_context`. The fields are `action`, `chain`, `action_finish`, `chain_finish`, `publication`, `ordinal` and `count`. Zero means absent, including a finish that has yet to occur. The opening boundary returns all zeros. Finishes record body completion before after rules. A publication header has ordinal zero. Only direct member facts have positive ordinals. `st_group_member(session,publication,ordinal,&event)` or `session:group_member(publication,ordinal)` reads a member directly. Handle resolution uses a binary search, scope lookup follows execution parents, and a separate index links marked openings to finishes.
- `st_event_at(session,position,&event)` and `st_event_position(session,event,&position)` convert between trusted journal positions and opaque `st_event` values. Both map zero to zero. Lua uses `session:event(position)` (default tail) and `session:position(event)`. Handles are branch-local. Never import a handle from an independent fork or match.
- `st_size`, `st_read`, `st_argument` and `st_at` expose trusted history. Rows start at one. Argument indices start at zero. A row includes the revision, actor, causal parent and optional evidence reference. Writes include a subject and old/new values. Completion results appear in after. Values include the change at the specified position.
- `st_save_stream` and `st_restore_stream` transfer the same bytes as the buffer calls through callbacks. Each callback returns 1 after transferring all requested bytes. Supply the exact total length on restore. Do not reenter the session from a callback. Discard incomplete writes.
- `st_save` with a null buffer measures the required byte length. Call again with that capacity. The session reuses the measured bytes until the copy succeeds or its revision changes. The immutable catalog fingerprint is computed once at open. `st_restore` needs a session with the same catalog and a trusted checkpoint. Inspection writes `STRATA05`. Replay and gameplay write `STRATA06`, which shares immutable collection payloads and repeated journal labels. An automatic compact session can restore matching version-five and version-six saves that kept all collections. The restored branch keeps that policy. An explicitly selected policy must match the save. Versions before five lack event identities and are rejected. The catalog fingerprint includes export permissions. The checksum detects corruption. `st_replay` takes zero for all accepted inputs or a one-based revision to omit on a fresh branch. Later answers and references to handles created outside the common prefix can invalidate omission.

## Player messages

A bound viewer resolves the type of each declared field and scalar query once with `st_projection_kind`. It maps entity, identity, event and list values to endpoint-local references. Reuse the same endpoint across reads. Reply with the exact published choice, including its type. A numeric range prompt still takes a number. A new binding, including after restore, issues new references.

Custom projection callbacks and route metadata carry game-specific data. Use a projection's `publish(value,ref)` to translate nested references and a candidate's `reference=true` or `references={"source","member"}` for public route data. Only expose approved facts in descriptions. Reference continuity ends when an object disappears from a published view. If concealment and reveal both happen between reads, rebind at concealment when continuity must end.

The trusted host creates one [viewer endpoint](../lua/viewer.lua) per actor. Its surface declares fields, preview fields, optional choice descriptions and a candidate generator. For collections, a trusted surface may select a list query and projected member fields. The query controls membership and must itself respect the intended audience. The viewer batches field checks through `st_project_many`. For private prerequisites, [offer attempts explicitly](players.md#keep-a-prerequisite-private). By default the endpoint advertises attempts and disables previews. Under `disclosure="legal"` a final route normally requires a successful or waiting command probe. A surface can supply a separate `probe` such as a boolean query. An expandable route without a probe is offered directly. Submission always checks the actual command. Surfaces may publish selected blocked reasons. The host passes only detached output to the player. See [binding and messages](players.md).

```lua
local view = endpoint({version=1,kind="view"})
local input = {version=1,kind="preview",revision=view.revision,route=view.routes[1].route}
local forecast = assert(endpoint(input))
input.kind, input.id = "submit", "client-request-1"
local receipt = assert(endpoint(input))
```

This example assumes an offered route. For a choice replace route with `answer=view.request.id` and supply `value`. When `view.request.requirement=="may"`, the player may instead send `decline=true` and omit `value`. This applies to preview and submission. Supplying both is invalid. A supplied zero is still an answer. Reuse the same receipt ID only for an identical retry. Request another view after a change. Authentication, transport and persistent receipts belong to the host. Never send session handles, raw rows, list handles or checkpoints to players.

## Limits

Each outer `permits` trial can spend up to 65,536 steps from a shared additional allowance of 4,194,304 steps per runtime evaluation. Nested trials spend the enclosing trial's budget. Exhaustion raises an error so a search cannot mistake unfinished work for a refusal.

A program has at most 4,096 tokens. A fresh input has a 65,536-step execution budget, including frame advancement. Maximum depths are 48 invocation frames per execution and 48 suspended executions. Lists have at most 65,536 entries. The C buffer calls `st_save` and `st_restore` have a 64 MiB limit. Use [streamed checkpoints](performance.md#save-a-long-match) for larger matches. Journal positions are 64-bit in C, with opaque signed 32-bit event slots and a limit of 2,147,483,647 allocated event serials per branch, including reserved gaps. LuaJIT number conversions have their usual integer precision limits.
