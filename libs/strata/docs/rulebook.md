# Publishing a game API

[Documentation](README.md) · [Native contract](api.md) · [Runnable game](../../../examples/strata/rulebook/game.lua) · [Expansion](../../../examples/strata/rulebook/expansion.lua) · [Temporary permission](../../../examples/strata/rulebook/passage.lua)

If you are starting with a rule sheet, the [Authoring Handbook](handbook/README.md) shows how to identify the operations your game needs and [when to share an action](handbook/composition.md#when-to-share-an-action).

A rulebook author chooses which queries and procedures an Ability may call. Strata checks each Ability against those exported signatures when the host opens the game. The game rules decide whether a particular call may succeed during play.

**Movement example.** The sample board defines `Move` and makes it available to Ability authors. Its distances, turn budget, flight and occupancy rules belong to this example. You can apply the same export mechanism to any operation in your own game.

## Write an Ability against the published operations

This example runs from the Strata root with the library path as the first script argument. Unit 3 starts beside an occupied Spot. Flight lets it share that Spot.

```lua
local S = require("lua.strata")
local a = require("lua.author")
local D = require("lua.standard.definition")
local C = require("lua.standard.content")
local game = dofile("../../examples/strata/rulebook/game.lua")
game.entities[3].flight = true

local api = C.interface(game)
local params = "unit:ref to:ref"
local advance = D.ability("Advance", params, {}, "event",
    api.Move{unit=a.arg("unit"), to=a.arg("to")})

local cast = D.command("Cast", params, {}, "event",
    a.invoke("Advance", a.arg("unit"), a.arg("to")))
local book = D.compose(C.install(game, {advance}), {definitions={cast}})
local s = S.open(arg[1], book)
assert(s:query(1, "Move.allowed", {3,6}) == 1)
local receipt = assert(s:submit(1, "Cast", {3,6}))
assert(s:query(1, "Destination", {receipt}) == 6)
```

Only the Advance declaration belongs to the Ability package. Cast is a trusted entry path. A game can charge for casting, choose subjects or queue the Ability there. The phase command Step calls Move independently and spends a movement component on success.

- `C.describe(book)` returns detached exported signatures ordered by name. Each has `name`, `kind`, `params` and `result`. `C.interface(book)` builds named calls from the same signatures and preserves each installed declaration. Use a string in `a.invoke` for a deliberately name-based call. A typed Action must match the installed Action even when a plain procedure has the same name. A scoped expression keeps its typed references through assembly, including nested queries and published facts. When transforming expressions, pass declaration and binding handles through unchanged. Missing or unknown keys fail when constructing the call. Use `api["Move.allowed"]{unit=unit,to=to}` for dotted names.
- [Inspect public requirements](semantics.md) with `C.describe(book,{semantics=true})`. This adds ordered inputs, known constraints and the public decision query when available.
- `C.install(book, abilities)` accepts Ability declarations. Native admission at `S.open` checks argument and result types, instruction permissions and every call. An error identifies the definition and instruction. There is no runtime Lua callback.
- An Ability may use parameters, controller, integer and boolean expressions, locals, guards, branches, ordered list operations, event comparisons and calls to exported queries or procedures. See the [native allowlist](../src/catalog/ability.cpp). State access, publishing facts, fixed entity references, direct historical reads, prompts and pending work require game operations.
- The trusted host owns the catalog. Loading Lua code and handing out a mutable game builder both require trust. This boundary constrains the compiled Ability body. It does not isolate arbitrary Lua or native code. Review every exported operation for what its arguments let callers do. Export and player visibility are independent.

## Define the rules once

Use [R](../lua/standard/rulebook.lua) for rule declarations. Use [D](../lua/standard/definition.lua) for underlying typed programs. Compose pieces with `D.compose`. Keep storage and internal procedures private by default.

| Declaration | Contract |
| --- | --- |
| `R.concept("Combatant",{extends="Permanent",where=...})` | Generates a public predicate on subject. Evaluate the parent first and skip the child predicate outside its domain. |
| `R.relation("Enemy",{from="Player",to="Permanent",where=...})` | Check both roles before applying the relation to origin and subject. These are live predicates over refs. A ref alone proves neither role. |
| `R.action("Move",{params=...,requires=...,apply=...,result=...,value=...})` | Generates a public procedure and Move.allowed query. Ordered requirements use `{"key",predicate}` or `{"key",permission="EnterSpot"}`. Failure names the first rejected check. The procedure sees effective inputs after before rules. |
| `D.export(def)` | Return an exported copy of a trusted query or procedure. The example exposes Destination, which validates the named Moved evidence. Relocate, Blockers and grant operations remain private. |

Use names when the reason for a requirement matters to the author. Both `R.action` and `R.assessment` accept the following ordered checks.

```lua
local requires = {
    {name="target", concept="Permanent", parameter="unit"},
    {name="ready", test=a.get(a.arg("unit"), "ready")},
}
```

Here the game defines `Permanent` and a boolean field called `ready`. The action declares `unit:ref`. If the concept is missing, [verification](handbook/testing.md#verify-the-rulebook-before-play) points to the action, the requirement and the parameter. Use one form per check. The tuple `{"ready", predicate}` and the named form compile to the same predicate. Keep requirements, program steps and definitions in dense lists starting at 1. A gap or a named entry in an ordered list is an authoring error.

`R.redirect` accepts an Action handle or a program name. For an Action generated by `R.action`, it compiles the same ordered substitutions into the Action and its `.allowed` query. Both check the effective arguments. Only the first matching contribution for each parameter evaluates its value. The original arguments remain available via `a.original`. A raw before rule attached directly to the procedure applies only to that procedure. See the [redirect tests](../tests/features/intervention/permissions/arbitration.lua). Use a [command probe](decisions.md) for a verdict that includes interception, entry costs, reactions and possible suspension. Add `parameter="to"` to a requirement to receive the requested and effective destination on rejection. The [movement tests](../tests/features/authoring/actions/rulebook.lua) verify that an illegal redirect fails and leaves state unchanged.

## Add a permission without changing Move

Declare `R.permission("EnterSpot",params)` as a piece of the game and use it in the occupancy requirement. Give the site the action's parameters in the same positional order. The generated selector also uses an internal parameter named `reserved`. An empty site denies entry. Trusted rule packages contribute alternatives at setup.

```lua
local R = require("lua.standard.rulebook")
game = R.extend(game, "EnterSpot", {
    Flight = {priority=10, where=a.both(a.get(unit,"flight"),a.negate(a.get(unit,"grounded")))},
})
```

Here `unit` is `a.arg("unit")`. This excerpt installs Flight once on a book that lacks that grant. Smaller integer priorities run first. Duplicate names, equal priorities and closed decisions reject composition. The first successful grant wins. The example tries clear space, Flight, Tiny and then Passage. Grounded suppresses Flight alone.

A grant supplies either a pure boolean `where` or an ordered `bindings` expression over [watch registrations](../lua/standard/watch.lua). The rule author filters for the right holder, subject, source and lifetime. The first binding with remaining capacity wins. Zero uses means unlimited. A single action reserves in requirement order and settles only after every check succeeds, before its apply steps. Allocation is greedy. It does not search for a different assignment if a later check fails. The reservation covers one invocation. A suspension in apply commits work so far under the ordinary pause contract.

The [Passage package](../../../examples/strata/rulebook/passage.lua) grants one use for exactly one friendly blocker. Its trusted part defines eligibility, issuance and expiry. The restricted Crossing Ability can request that grant. The [tests](../tests/features/intervention/permissions/passage.lua) exercise suppression, competing charges, expiry and restoration. A committed EnterSpot.selected begin row carries the exact source query completion and cost list. EnterSpot.use receives that selection as an event. These are trusted journal details.

## Take an exact receipt forward

`a.publish("Moved",unit,origin,to)` returns the fact's event handle even when a reaction immediately moves the unit again. The caller can pass that handle through an exported query. Follow in the expansion uses the previous destination and rechecks the current Enemy relation. Use `a.history` when the intended meaning really is the latest matching occurrence.

A row coordinate is useful for inspection. A stored dependency uses type `event`. See [evidence and reconstruction](api.md#evidence-available-inside-rules) before migrating authored programs or checkpoints.

## Actions, chains and grouped facts

Each invocation of `D.ability` opens a chain. `R.action` marks the procedure that applies the action. A trusted author can also label a procedure or command with `D.scope(definition,"action")` or `D.scope(definition,"chain")`. Helpers such as Relocate inherit the surrounding scope. Keep these labels independent of which operations are exported.

Continue the Advance example above with the event it returned.

```lua
local context = s:context(receipt)
assert(s:occurrence(context.chain).name == "Advance")
assert(s:occurrence(context.action).name == "Move")
assert(s:occurrence(context.action_finish).result == receipt)
```

The opening event stays stable through a pause. A finish becomes available when its body finishes, before its after rules. A nested Move has a different action and can share the same chain. An interrupt starts outside the interrupted chain. For broader causal links, including prior queued work, use `a.caused_by`. For enclosing named helpers use `a.ancestor`.

By default `a.emit` and `a.publish` dispatch reactions inline. To make several facts visible together, use a publication in the trusted action. This example assumes typed expressions for the target and amounts.

```lua
local group = a.publication({
    a.emit("DamageApplied", target, amount, applied),
    a.when(a.lt(0, applied), {a.emit("HPLoss", target, applied)}),
})
local capture = a.let("receipt", group)
```

Use `a.together(steps)` when the caller does not need the group handle. Conditions and queries inside the block see history before publication. An empty group returns the opening sentinel and emits no rows. After validation every member becomes visible, then reactions run in member order. If the first reaction deals damage again, the new hit has its own publication. From the first reaction, `a.group_of(a.anchor())` still selects the original group. Check `a.group_size(groupEvent)` before using `a.group_member(groupEvent,2)`. Here the condition omits `HPLoss` when the applied loss is zero.

Use `a.batch` for writes that share a baseline and `a.together` for facts whose reactions need the full set. A simultaneous swap can use both to change the two positions and announce both departures. A chain identifies related work across pauses. Input rollback still applies one accepted revision at a time. The [publication tests](../tests/features/history/projection/publication.lua) demonstrate all three boundaries.
