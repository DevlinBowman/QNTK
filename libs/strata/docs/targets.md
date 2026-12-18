# Targets, selections and spatial patterns

[Documentation](README.md) · [Symbolic definitions](symbols.md) · [Standard mechanics](standard.md)

A selector describes which values are eligible. A target binds a particular value to a pending operation. A selection can also ask for a value later, when an effect actually runs.

## Discover dependent inputs

`S.Targets.candidate` exposes one level of an installed target declaration at a time. Expanding a prefix asks for the next input. A deferred declaration can be directly playable while still accepting additional inputs. The client chooses how to present these possibilities.

For an ordinary command that must be probed with all its arguments, use `S.Targets.discover(session, actor, inputs, offer)`. Each ordered input has a name and either a query or a `values(args)` callback. Both receive the preceding values in declaration order. The callback returns a dense list. The `offer(bindings, args)` callback builds a proposal from named and positional values. Strata’s viewer probes the resulting complete commands when disclosure is legal.

`S.Route` supplies the common source, target and optional alternative convention. Both forms use the [same traversal](../lua/standard/targets/discovery.lua). The [proposal test](../tests/features/player/decisions/contract_proposal_tree.lua) compares complete and expandable results and adds a third target and dependent prices.

## A complete targeted command

In the [courier example](../../../examples/strata/courier/dispatch.lua), a dispatcher selects a parcel and a destination. The second selector excludes the parcel’s present location.

```lua
local graph = S.Symbols.catalog()
local parcel = S.Targets.bind("parcel", Packages)
local to = S.Targets.bind("to", Destinations, {anchor = parcel})

local send = S.Targets.command(graph, Dispatch, {
    targets = {parcel, to},
    requires = {{"dispatcher", a.get(a.actor(), "dispatcher")}},
    apply = {a.set(parcel, "location", to), a.set(to, "room", false)},
})
```

Here `S` is `require("lua.standard")` and `a` is `require("lua.author")`. Declare `Dispatch` as an Action symbol. Each Selector symbol declares its result concept and query. A selector with an anchor declares the expected concept of that earlier target. Its query receives that value. The example supplies the two queries, fields and entities, then passes the composed book to `graph:compile(book)`.

Strata derives the choice and legality queries, command signatures, prompts, pending argument layout, execution checks and inspection data. The default command resolves immediately after selection. Use `defer=false` to require every input up front.

### Who decides when an action resolves?

If players may respond, give the catalog a priority policy. Here two players take turns responding. The game has chosen a third entity to hold the clock.

```lua
local review = S.Prefabs.stack("Review", {
    scope = a.ref(3), participants = a.list(a.ref(1), a.ref(2)), first = 1,
})
local graph = S.Symbols.catalog{settlement = review}
```

Build the commands with this graph and pass the composed game to `graph:compile`. The catalog installs the stack once. Every targeted command checks priority and hands off after admission. Use `review.pass` to pass. For automatic ordered resolution use `S.Prefabs.queue("Orders")` as the settlement policy. An individual command can set `queued=false` to resolve immediately. Use `queued=true` without a catalog policy only if your game already schedules the pending work.

### Which actions can a player discover?

The game decides which actions and eligibility information may be public. If players may see legal choices, pass the action symbols to the viewer. The [runnable example](../tests/features/authoring/composition/declaration_assembly.lua) also checks wrong-seat submissions, restoration and history.

```lua
local endpoint = require("lua.viewer")(session, actor, {
    disclosure = "legal",
    candidates = S.Targets.offers(session, actor, {Dispatch}),
})
local page = assert(require("lua.player").read(endpoint))
for action, methods in page:actions() do
    -- Use page:choices(action) for more inputs and page:submit(action) to commit.
end
```

The viewer replaces native references with player references. Only include actions whose legal choices may be disclosed to this player. For a hidden prerequisite use the [viewer](players.md) offer policy instead.

For abilities attached to individual objects, `S.Declaration.members` takes the record collection, member key field, source parameter and queries for membership and options. It supplies `members`, `options`, `choices`, `check`, `project`, `play` and `offer`. The last appends candidates for a source the game has chosen to show. Each submitted option is matched to the current session by key and method before the command checks membership. When prices differ, `page:actions()` yields one entry for the member and its available payment methods in declaration order.

## Inspect and submit

```lua
local T = S.Targets
local record = session:record("Targets", Dispatch.id)
local name, options = T.choices(session, 1, record, {}, {parcel=2})
local proposal = {parcel=2, to=4}
local verdict = T.check(session, 1, record, {}, proposal)
if verdict.ok then
    assert(T.submit(session, 1, record, {}, proposal))
end
```

The empty table is the fixed argument list for this standalone command. A game with its own activation context can supply a source and membership there. Keep the record on the trusted host. Use `T.candidate` with the viewer when the player should see only authorized descriptions.

* Supply all entity targets or omit the whole group for interactive selection. A partial group returns `incomplete` at the missing parameter before payment. An unknown key returns `blocked`.
* Payment inputs and pending-work targets are required before submission unless a payment is waived. Independent work targets come before the deferrable group in the command. A work target that depends on a selected entity requires the full proposal. Resolution and Stack inspection preserve the authored order.
* `T.project` accepts complete named proposals for a single batched probe. A session can change between probe and submission. Submission enforces the current rules again.

The [headless test](../tests/features/targets/assignment/target_plan.lua) also submits an empty group, saves at the second question and resumes with the original chooser. Larger applications can use `T.define` and `plan:install` to insert their own commitment, settlement and timing policy. Those use the same plan as `T.command`.

## Which rule owns a target?

When a game links a declared input, it can add an eligibility condition through `T.link(scope, input, selectors, refinements)`. The optional table maps an authored selector handle to a registered filter derived from it. Each intervening filter must preserve the original subjects. The catalog points to the effective filter and follows its `from` relationship back to the authored selector. A sibling filter, even one with the same result type, cannot establish that relationship. See the [refinement checks](../tests/features/targets/bindings/contract_target_refinement.lua).

For repeated fragments, create one `local root = T.instances(explicitTargets)` per declaration. Call `local use = root.child(fragment.targets)` for each occurrence, append `use.targets` in order and translate the fragment's expressions with `use.read(expression)`. Nested fragments call `use.child`. An outside expression may read a unique earlier binding through `root.read`. If a handle was declared twice, only the individual scopes can identify their own instance. Discover the resulting input names from the linked plan.

The selector supplies the ordered population. Repeated identities keep their first position. A custom `accepts(selector, context, item)` further restricts that population. It must be a pure condition that works for each affected selector. A proposed entity outside the population fails even if `accepts` returns true. A pending-work selector also keeps its declared controller, source and domain checks.

Use `requires` for a condition of **declaring the action**. The chooser can see an actor-only condition before any input exists. When a condition reads a chosen input, Strata needs a complete proposal before commitment. It uses the route's own `.allowed` decision to filter the final choices, including structured requirements and permission reservations. A redirect also needs concrete arguments. Check the installed record's `direct` flag before offering the shortcut that omits the entire group. [Admission examples](../tests/features/targets/assignment/contract_target_admission.lua)

Use the selector or `accepts` for a condition that must **still hold at resolution**. For example, losing an enemy relationship can invalidate an already chosen target. Spending the last ticket on admission should leave that paid action playable. An earlier choice can narrow an anchored or excluded successor. Exclusions apply to the named pair only. [Path examples](../tests/features/targets/assignment/contract_target_paths.lua)

A partial choice is a prefix. Arbitrary conditions on a later argument and subsequent changes to live state can still prevent completion. Use `T.check` or `T.project` for a verdict on a complete proposal.

## Named payment results

For an ordinary command, declare what it costs and refer to the selected subject directly. The [trip example](../tests/support/cost_command.lua) uses a currency and a ticket.

```lua
local Coins = S.Payment.Cost("Coins", {balance=balance})
local Surrender = S.Payment.Cost("Surrender", {
    product=Ticket,
    candidates=function() return a.lookup(unused, true) end,
    debit=function(_, item) return {a.set(item, unused, false)} end,
})
local paid = Surrender("ticket")
local stop = S.Targets.bind("stop", stops)
local trip = S.Targets.command(graph, Trip, {
    costs={Coins(2), paid},
    targets={stop},
    apply={a.set(stop, "used", paid.product)},
})
local game = graph:compile(S.compose(setup, trip))
```

The command uses the actor as payer, source and default supplier. A cost can select a different supplier. The catalog installs shared payment procedures, declaration evidence and the inferred receipt definitions once. The chosen ticket is local to this command. A same-named binding from another declaration is rejected. `product` names the selected input in every game. A cost can also expose a domain name with `as="card"`, as Quali does for Discard.

### Prices that depend on the selected target

Pass an integer field to a resource cost, for example `costs={Ticket(1), Fee(price)}`. The [mixed-price test](../tests/features/targets/assignment/target_price.lua) uses this form. The target plan requires one explicit entity target, filters candidates by the complete bill and checks the price again at submission. Setting `defer=true` conflicts with that requirement. A [pricing policy](../lua/standard/payment/pricing/bill.lua) uses the same path when no concrete target has been supplied.

The linked input has `priced=true` when its selection determines the bill. A payment product has `payment=true`, which `Targets.candidate` also carries into the published choice data. Consumers can inspect these properties without scanning the costs or counting leading payment slots.

### An optional payment during resolution

A later offer evaluates its own terms when reached. Inside a linked effect use `S.Payment.offers()` to build a choice. An explicit registry restricts the accepted cost identities.

```lua
local offers = S.Payment.offers()
local options = offers.Methods{
    {id="cash", costs={Coins(2)}},
    {id="ticket", costs={Surrender()}},
}
local fare = offers.Payment("fare", a.controller(), a.controller(), options, true)
local effects = {
    a.let("decision", fare),
    a.when(offers.Paid(a.var("decision")), {a.set(a.controller(), "boarded", true)}),
}
```

Use `graph:compile` as above. A custom rulebook that assembles in stages can call `S.Payment.link(scope, costs, registry)` for typed declaration inputs and `offers.compile(graph, entities, option)` for linked offers with a custom payment policy.

The trusted host can read `S.Payment.inspectResolution(session, actor, work)` for the latest decision. Keep its `step` and call `S.Payment.inspectStep(session, actor, step)` to follow that particular choice across later payments. The decision’s symbol identifies the offer definition. The step identifies one invocation. `S.Payment.events(cost)` supplies the exact debit and adjustment fact names for a rule that observes that cost’s operation.

### Explicit payment plans

Use `payment=` for an existing plan with custom authority, variable prices or conditional use. Supply only one of `costs` and `payment`.

The [workshop example](../tests/features/payment/selection/payment_products.lua) requires a spare part to repair a bench. A fee of zero waives that requirement. Declare the name on the cost once.

```lua
local part = S.Payment.Selection{
    operation="ReturnPart", bind="part", subject=a.actor(),
    candidates=a.lookup("spare", true), amount=a.get(a.actor(), "fee"),
}
local destination = S.Targets.bind("destination", benches)
local repair = S.Targets.command(graph, action, {
    payment=S.Payment.All{payer=a.actor(), source=a.actor(), terms={part}},
    targets={destination}, queued=true,
    apply={
        a.set(destination, "fixed", true),
        a.when(part.present, {a.set(destination, "used", part.value)}),
    },
})
```

The command supplies its declaration evidence. Compose `S.Payment.library({"ReturnPart"})` for this custom debit operation. Supply `{part=2}` to reserve the first subject and choose the bench interactively. If the price rises, further choices complete the payment. If the fee is waived, omit `part`. Supplying any value for a waived input rejects the proposal. Reading `part.value` requires a subject, so guard optional use with `part.present`.

A trusted host can inspect `S.Payment.products(session, work, record).part` even after settlement. Its `present` flag distinguishes a waiver from every possible payer or subject. Its `subject` holds the first committed entity when present. Use the receipt lines for the complete payment.

## Combining filters

Pass a list of entity filters as the source of a filter. The branches must return the same concept and require the same anchor. Results keep their first position in branch order. A shared constraint applies to the combined set. The single-item check uses each branch's membership test, including its own conditions.

```lua
local Accessible = S.Selection.filter("Accessible", {InRange, OnSite}, {
    requires = Targetable,
})
```

Each contextual branch receives the same origin and source. The [filter contract](../tests/features/selection/contract_filters.lua) checks overlap, type mismatches and membership after a controller change.

## Resolution selections

A filter answers a question without yielding. Bind it to a target to choose during declaration. Pass it to `Selection.from` to ask again when an effect runs. This [standalone command](../tests/support/filter_command.lua) makes a newly filled depot unavailable for a backup.

```lua
local Depots = S.Selection.filter("Depots", All)
local Open = S.Selection.filter("Open", Depots, {requires=HasRoom, where=Authorized})
local to = S.Targets.bind("to", Open)
local command = S.Targets.command(graph, Route, {
    targets = {to},
    apply = {
        a.set(to, "room", false),
        S.Selection.may("backup", {
            a.let("next", S.Selection.from(Open, "reserve")),
            a.set(a.var("next"), "room", false),
        }),
    },
})
```

Call `graph:compile(S.compose(setup, command))` once. A default catalog discovers filters through linked targets and selections. An explicit `{selectors=selectors}` catalog restricts resolution choices to registered identities. Larger rulebooks may install `S.Selection.compile(graph, policy)` separately and publish records after composing the remaining rules.

Use `Selection.pick(prompt, items, chooser)` for an existing list and `Selection.may(prompt, steps, chooser)` for optional steps. Omit the chooser to follow the selection policy. An explicit chooser receives the prompt and owns the answer. Control of the enclosing action stays with its original player. See the [selection policy tests](../tests/features/selection/contract_selection_policy.lua).

A contextual filter in a standalone command defaults to the controller. A custom scope can supply `graph:scope(owner, {origin=caster, source=spell})`. A projection reads position from the origin and offsets from the source. A choice with an explicit origin overrides that default. Set both `minimum` and `maximum` for bounded choices. Pending-work selections choose one occurrence.

## Capturing work inputs

Declare the type and value of each work input together. The plan uses these expressions for admission and passes their captured values to resolution.

```lua
local plan = S.Targets.define{
    origin="sender",
    context={
        {name="sender", type="ref", value=a.arg("from")},
        {name="amount", type="int", value=a.add(a.arg("quantity"), 1)},
    },
    targets={destination},
}
```

Pass the plan directly to `Timing.admit`. For a requested command, `plan:install` reads the command signature and forwards only arguments used by the commit steps. A permit used exclusively by admission checks ends there. The [delivery test](../tests/features/targets/bindings/contract_target_context.lua) exercises immediate submission, deferred targeting, restoration and replay. Explicit `forward` and `values` remain available for a deliberate rename or conversion.

For a plan whose expressions vary between callers, use a signature such as `context="actor:ref active:bool"` and supply `inputs={actor=actor, active=false}` at admission. Mixing the two forms fails at setup. Both derive target lists, payment products, occurrence slots and effect arguments through the same plan. An ordered `captures` entry such as `{name="declaredAt", type="event", value=a.anchor()}` stays on the work. Add `effect=true` when the effect also needs the capture.

## Selecting pending work

A pending domain identifies a kind of work by its binding receipt. The controller can change while the receipt keeps the original source. The [delivery test](../tests/support/pending_targets.lua) uses this distinction to handle an intervention on one of several shipments.

```lua
local Delivery = S.Symbols.define("Concept", "Delivery", {identity="event"})
local jobs = S.Pending.domain(Delivery, {
    binding="Filed", params="depot:id priority:int region:int",
    source="depot", group="priority", filters={"region"},
})
local other = jobs:selector("OtherDelivery", {controller="other"})
local from = S.Targets.bind("from", depot)
local job = S.Targets.bind("job", other, {source=from, priority=2, region=7})
local later = S.Selection.from(other, "delivery", {source=a.ref(3), priority=2, region=7})
```

Here `depot` is an entity selector. Use `targets={from,job}` on a command to ask for an eligible depot, then for a shipment from there. Use `later` in an effect to make the choice during resolution. The first question excludes depots with no matching shipments. Both paths check live control, the exact work identity and its binding. The controller can be `"self"`, `"other"` or `"any"` (default). A transfer immediately changes which player matches. The older `enemy=true` spelling also selects the other controller. Only an accepted selection grants `jobs.selected(work, target)`.

Declare any additional integer receipt fields in `filters`. All specified values must match on one receipt. Omission or zero leaves that field unrestricted. `group` also declares a filter and exposes its `groupOf` query. These restrictions never change the order of eligible sources or pending work.

Use `jobs.contract(work, {depot=a.id(source), priority=2, region=7})` to publish the binding. Strata supplies the work field and rejects missing or unexpected fields. Without a name, the default fact is `DeliveryBound`. For an existing fact, supply `binding` alone and keep its publisher. A linked selector installs the domain through `graph:compile`. A manually assembled rulebook can compose `jobs.contract:build()` once.

```lua
local actions = S.Pending.interventions(jobs.contract, {
    participant=dispatcher, transfer="Assign", cancel="Recall",
})
```

Compose `actions:build()` and use `actions.transfer(job, player)` or `actions.cancel(job)` from the selecting work. Here `dispatcher` is the game's eligibility predicate. Transfer requires a different eligible controller. Cancellation supports a `dispose(target)` callback returning steps to run after removal and before publication. Both operations identify the resolving work and the exact native transition. Transferring an already visible prompt is a separate disclosure decision handled by `S.Timing.transfer`.

On the trusted host, `S.Pending.binding(session, actor, jobs.contract, work, through)` returns named fields and the receipt. List fields are detached arrays. Tools that need the raw collection handles can call `session:inputsAt(receipt)`. An optional cutoff before publication returns no binding. `S.Timing.inspectAdmission(session, actor, query, work)` translates a resolver's admission query to a state and, where blocked, a cause.

## Keeping one plan across work lifetimes

Pass the bound `plan` to `S.Timing.admit` for an earned reaction. The plan supplies argument order, prompts and selection evidence. `plan:available(context)` checks candidate pools before admission. A dependent choice still needs its actual anchor. Pass the same plan to `S.Timing.resolver` for both preview and resolution. The game's optional admission function supplies extra source and per-target checks. A retarget entry accepts the same plan. Its optional search query reports current membership, while the retarget action checks authority and the proposed list.

For an [independent copy](../tests/support/copy_plan.lua), declare a `key` field on the pending domain and register each copyable queued procedure once.

```lua
local jobs = S.Pending.domain(Delivery, {params="route:int", key="route"})
local function file(work) return {jobs.contract(work, {route=1})} end
local copies = S.Timing.copies("Duplicate", {domain=jobs.contract, controller=a.actor()})
copies:add(1, "Ship", profile, {plan=plan, committed=file})
local duplicate = copies:invoke(original, true)
```

In this example the binding includes a numeric route key, and `file(copy)` returns the steps for filing a new shipment. Compose `copies.book` and issue `duplicate` only after the game authorizes the operation. Passing true reopens selection on the new work. Passing false retains the answers. Both preserve payment products. Only captures marked `onReselect=true` renew when targets reopen. The copy receipt precedes any prompt and the committed callback follows successful admission. Cancelled originals require explicit `allowCancelled=true` plus the game's own authorization check.

## Reusable footprints

```lua
local sweep = S.Space.patterns("Sweep", entities)
sweep:add(1, {{0, 1}, {1, 0}})
sweep:add(2, {})
local scan = sweep:project("Scan", {grid="Warehouse"})
```

Provide a dense entity list or an allocation callback. Keys start at one and increase by one. Declare every footprint before projecting, testing existence or composing `sweep:library()`. Compose that library once alongside the projection. Each point is an integer pair in right, forward order relative to the origin’s facing. Duplicate points fail before allocation. An empty footprint is a valid definition.

`Scan` returns occupants in offset order. `Scan.contains` checks a single subject. `sweep:known(key)` distinguishes an unknown key from an empty footprint. The [scanner test](../tests/features/space/patterns/pattern_catalog.lua) covers rotation, membership, invalid data and replay.
