# Performance and memory

[Documentation](README.md) · [Headless decisions](decisions.md) · [Native API](api.md)

## Ask for the smallest useful answer

A rule can narrow a search using an ordinary field. The engine indexes only fields named in admitted lookup instructions. A lookup returns live entity references ordered by ID, including entities with the matching default value. The native type checker requires the same scalar type as the field. Lists use content equality and are excluded. Restricted Abilities need an exported game query.

Use `a.has_value(field,value)` when only existence matters. It seeks the first possible entry in the same index, checks its key and returns a boolean without allocating a result list. For example, an Action can skip all response planning if no binding of its kind exists. To combine two strictly increasing identity lists in ascending order, use `a.merge_ids(left,right)`. It checks that each input is strictly increasing, merges in linear time and emits shared identities once. `a.union` preserves first appearance when list order has gameplay meaning. [Index checks](../tests/features/state/indexes/lookup.lua) compare live scans after mutation, rejection, suspension, restore and retirement.

Run `luajit tools/audit/presence.lua build/libstrata.dylib` with your library path to [compare existence and enumeration](../tools/audit/presence.lua). It reports median CPU time over seven batches, including Lua calls and clearing the result cache before each query. The 100,000-member case tests existence alone because materializing that list would exceed the 65,536-item limit. This measures one indexed predicate. It excludes setup, writes and gameplay resolution.

For example, a board game can define a `location` field and look up pieces on one spot before applying its own blocking rule. The field, the `Permanent` predicate and the `tiny` flag below belong to the [sample movement rules](../../../examples/strata/rulebook/game.lua).

```lua
local nearby = a.lookup("location", a.arg("to"))
local c = a.var("candidate")
local blockers = a.filter(nearby, "candidate",
    a.both(a.invoke("Permanent",c), a.negate(a.get(c,"tiny"))))
```

This is one application of a generic equality index. The standard registration library uses the same mechanism to find grants by kind. The rule author chooses what should be indexed. A lookup costs a tree search plus the number of returned matches. Every indexed field adds one ordered entry per live entity and maintenance on writes, creation and retirement. A broad bucket or a predicate with no selective field can still be expensive.

For trusted callers, `session:viability(actor, proposals, revision)` returns a dense boolean array. A true entry permits progress. Check `mask.waiting[i]` for an accepted command that needs another decision. False means stop. Check `mask.invalid[i]` to distinguish a bad proposal from a rule refusal. Only expand children when the parent can proceed. A waiting parent needs an answer before descendants can be predicted reliably. A subsequent `session:probe` can reuse the detailed verdict.

The [session cache](../src/api/lookup_cache.hpp) retains exact command probes, boolean inspections, scalar queries and list queries, including blocked decisions. Session, revision, actor, request kind, operation and ordered arguments determine reuse. The result is private to its branch. A successful input invalidates previous answers. A failed input preserves them. Submissions always run the authoritative command. No memoized value bypasses commit checks. A different destination is a different proposal. No dependency across revisions is inferred.

There are at most 4,096 retained answers per session, evicted in least-recently-used order. Operations with names over 256 bytes, more than 64 arguments, lists over 1,024 members, invalid candidates and execution errors bypass retention. Returned lists are detached. `session:lookup_stats()` reports revision, evaluated, reused and retained. `session:clear_lookups()` frees retained answers and resets counts. Neither affects state or replay. The C calls are `st_lookup_stats` and `st_clear_lookups`.

## Pending dependencies

`a.linked_work(sources)` seeks into an ordered source and queue-origin index. A single source needs one seek and visits its own matches. Multiple sources merge in reverse admission order. Enqueue links, inherited copies and removals update the index with rollback support. Restore rebuilds it from the pending queue. The index covers discovery. Removing a buried entry from the ordered vector can still shift unrelated items.

Run `luajit tools/audit/work_links.lua build/libstrata.dylib` with the path to the built library. The [audit](../tools/audit/work_links.lua) holds the two result handles fixed while adding 50,000 entries linked to another source. It reports the median CPU time per lookup over seven batches of 1,000 calls, including cache clearing and Lua result validation. Queue construction and removal are outside the timed section.

## Budget for match length

A fast opening position can hide a costly endgame. Measure representative commands near the beginning and end of a match. Include a position with many available commands and one with a long reaction chain.

- Time candidate generation, probing, applying one accepted input and building the player view separately. Repeat with fresh proposals and with identical proposals at the same revision.
- Inspect `s:lookup_stats()` to distinguish reuse from new evaluations. A broad lookup can still visit many entities even with an index.
- Check `s:size()` for journal growth and `#s:save()` for checkpoint bytes. Live memory also includes indexes, caches and any branches retained by the host.
- Measure restore and replay separately. Full replay runs the accepted inputs again, then streams the original and rebuilt checkpoint layouts through the checksum calculation. This adds two serialization passes. Each uses the ordinary 64 KiB transfer block and the codec’s label dictionary. An intentional omission creates a different history and skips the equality check. A takeback may rebuild from setup.

Compare your largest practical game with the [execution and checkpoint limits](api.md#limits). A host can release unneeded forks and bound its own receipt storage. Keep evidence that future game rules still need.

## Choose a history policy

Start with the questions that later rules or the host need to answer. A rule that reacts to a hit needs the hit during resolution. A rule that asks for the amount dealt this round can often use one total per source. A replay viewer that shows every hit needs the original records.

Omit `history` to keep full inspection. To reduce the journal, set the policy on the assembled rulebook before calling `Session.open`. This example assumes the game defines the three named facts and a `Damage` fact with `source:ref amount:int`.

```lua
local H = require("lua.standard.history")
local a = require("lua.author")

local total = H.query("RoundDamage", "unit:ref", {
    event = "Damage", by = "source", match = a.arg("unit"),
    during = H.current("RoundStarted"),
    reduce = "sum", value = function(hit) return hit:field("amount") end,
})
table.insert(book.definitions, total)
book.history = {
    mode = "replay",
    periods = {round = {begins = "RoundStarted", ends = "RoundSettled"}},
    retain = {Winner = "match"},
    limits = {Damage = "round"},
}
```

Here the author wants raw damage receipts available until the round settles. Remove the `limits` entry if the total alone suffices. With no other reader or structural dependency, Strata can skip the receipts altogether. An existing query or reaction can demand more evidence. Ask the admitted session why a definition is retained with `s:retention().Damage` or run `luajit tools/verify.lua build/libstrata.dylib GAME.lua --history`. Each entry reports `reachable`, `transient`, payload `lifetime` and `reason`, including reductions and their consumers.

| Mode | Guarantee |
| --- | --- |
| `inspection` | Full execution trace and accepted inputs. This is the default. |
| `replay` | Compiled evidence and accepted inputs for replay and counterfactual branches. |
| `gameplay` | Compiled evidence and resumable saves. Input history is omitted unless takeback requires it. Calling replay without retained inputs fails explicitly. |

**Host readers.** Declare extra needs with `retain`. A named period is a minimum. A rule may force longer retention. `limits` sets a hard cutoff on the raw payload of a standalone fact. Incompatible readers, grouped publications, inspection and takeback scopes that can cross the boundary produce `history.lifetime_conflict`. Remove the limit to inspect the full set of readers. A close becomes effective after the whole input succeeds and no decision remains suspended. A refusal rolls back both the close and the aggregate updates. A new round may already have started within that input. Only occurrences through the close expire.

**Rule readers.** Compact modes maintain counts, existence and direct integer sums over the match, since a flat opening or over the most recently closed flat interval. Identical reductions share storage. `H.current` resets at the next opening. `H.previous` freezes at the closing occurrence. Use linked intervals for nested visits. Predicates, computed values, linked intervals and arbitrary historical lookups keep the indexed evidence they inspect. Check the [period example](../tests/features/history/retention/history_planner.lua) for a suspended closing decision and a previous-round total.

**Match selection.** By default every command, interrupt and query is a possible host entry point. Supply `history.roots` as a nonempty list to restrict the host to specific names. Include every query used by views and every command the match may introduce. The compiler follows their calls, reactions, queued work, replacements and all possible route targets. An excluded entry point fails at the host boundary. Forks inherit the frozen plan. A save requires the same compiled rules and policy.

**Nonrecursive calls.** A protected definition whose synchronous calls are all statically bound needs no runtime check or additional checkpoint marker. When a computed dispatch or pending resolution can be reached, Strata checks the existing frames on entry and fingerprints the guard. Saves made without that guard fail with `catalog mismatch` in any history mode. The marker also applies when a particular play never selects the recursive path.

**Upgrading compact saves.** A catalog where a queue rewrite adds a reachable definition now has a different compact history fingerprint. Older `gameplay` and `replay` saves for that catalog fail with `catalog mismatch` because the previous planner may have discarded necessary evidence. Start a fresh match for those catalogs. Inspection saves and catalogs where every replacement was already reachable retain their existing fingerprints.

**References.** Pass a retained event directly to `s:occurrence(event)` or `s:at(event, entity, field)`. Strata resolves the event even when a checkpoint moves its journal row. After the payload expires, an identity can still establish order and ancestry. Attempts to read expired inputs fail explicitly. Host searches reject transient definitions and return only the retained window for limited facts. Request match retention if a host needs the entire sequence.

Forks share pages of journal entries, immutable lists and inputs. A write detaches a shared tail page. Live state and mutable indexes remain branch-local. A checkpoint copies the history indexes and rebuilds the affected suffix while retaining unchanged prefix pages. The cost depends on the retained indexes and how far back the earliest expired fact lies. Long-lived state, event identities, input logs, write history and list values can still grow. Measure the workload before adding periodic cleanup.

### Track field history and temporary collections

Suppose an activity panel shows where the source of the last hit stood when it dealt damage. Using the round policy above and fields named `x` and `y`, the trusted host can ask directly.

```lua
local hit = s:latest("Damage")
if hit then
    local location = s:at(hit.event, hit.inputs.source, {"x", "y"})
    print(hit.inputs.amount, location.x, location.y)
end
```

The round limit lets Strata retire hit details when the round settles. To keep every hit available to the panel for the whole match, remove the round limit on `Damage` and add `Damage = "match"` to `retain`.

**Field history.** Strata finds historical reads such as `a.at` and `a.last_at` in compiled rules. It separately tracks changed entities for `a.changed`. If only the host asks for an earlier field value, the first such read in a compact session can scan the retained journal once for that field. Subsequent reads reuse the index. A fork inherits it. A restore can rebuild it on demand. The optional `history.fields` setting lets a tool build particular indexes from the start if that first read is time-sensitive.

**Lifetime changes.** A reachable `a.created_since` or `a.retired_since` enables a chronological view of the same journal positions used by `a.existed`. It adds one position per creation or removal in memory. Checkpoints rebuild it from the journal. Each query seeks past the supplied event and checks the later lifecycle rows against membership at the opposite boundary. Departures also require sorting by ID. The collection limit applies to each result. A separate lookup that enumerates an entire station can still produce a large list.

In the [three-wave fixture](../tests/features/settlement/contract_settlement_retirement.lua) with 30,000 initial entities and the presence predicate, one dispatch added 5,519 bytes to a full inspection save. The previous boundary snapshots added 966,595 bytes with the same setup. The fixture now uses 65,537 initial entities to catch any return to enumerating the entire world.

**Collections.** Replay and gameplay automatically release temporary list contents once the outer command settles. Published results, fields, requests and records remain readable. A pending decision protects scratch values through forks and restores. Inspection keeps every value. Tools that need to inspect arbitrary intermediates in compact modes can set `history.collections = "all"`.

**Diagnostics.** `s:field_retention("hp")` reports reconstruction (`deltas`) and change (`changes`) indexes. Every committed write remains evidence because even an equal assignment can put a correction outside its scope. Only a different stored value needs a reconstruction entry. Two distinct list handles can share one payload. Change queries compare their ordered contents.

Call `s:storage()` at a checkpoint to see logical `handles`, `expired` slots, `pending` scratch slots and `distinct` committed contents. Counts exclude the empty list. Compare `writes` with `deltas` and `changes` to see how many entries the indexes actually hold. This diagnostic scans retained storage. Keep it outside timed gameplay loops.

## Compare retained history

The [retention benchmark](../tools/audit/retention.lua) plays eight facts and a score update per action. Both variants check the same total. One counts by actor from the action boundary. The other also retains collections to group each occurrence by its event. Run both from the Strata root.

```sh
luajit tools/audit/retention.lua build/libstrata.dylib count 20000
luajit tools/audit/retention.lua build/libstrata.dylib index 20000
```

At 20,000 actions both had 220,000 journal rows. The count run saved 25,140,165 bytes (37.46% of 64 MiB). The indexed run saved 37,940,165 bytes (56.54%). That is 640 extra bytes per action in this particular program. The percentages compare each result with the legacy C buffer capacity. Row counts alone cannot predict storage needs.

Use a count when the rule only needs the number. Use a group when another step needs the actual members. Test the distinction with your own largest match, including suspended decisions. The benchmark checks independent forks and byte-identical restore and replay at each sample. At 40,000 actions the indexed run saved, restored and replayed 75,880,165 bytes with 440,000 journal rows.

## Save a long match

The Lua calls `s:save()` and `s:restore(bytes)` support checkpoints beyond the 64 MiB C buffer limit. When the host should avoid holding a whole checkpoint string, use the streaming calls. The host supplies an open binary output or input and owns closing the files. Publish the saved file only after writing and closing it successfully.

```lua
local length = s:save_to(function(block)
    return output:write(block)
end)

-- Read the completed file from its beginning.
local resumed = s:restore_from(function(count)
    return input:read(count)
end, length)
```

The writer transfers at most 64 KiB per call. The reader requests exact counts, which can differ from the writer’s block sizes. Do not call back into the session during a transfer. The catalog, checksum and restored state are checked before the host receives a new session. Streaming bounds the transfer buffer. The running match still retains its evidence, including the journal and immutable lists. See [the large suspended match test](../tests/features/session/checkpoint_stream.lua).
