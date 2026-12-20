# Strata standard library

[Documentation](README.md) · [Complete rulebook example](../../../examples/strata/inventory.lua) · [Public C contract](api.md) · [Projection tests](../tests/features/space/grid/inventory.lua)

Quali examples in this reference describe an external game. Its rules and comparisons live in the game checkout.

Use `require("lua.standard")` to build fragments for a game. Compose each fragment once with the setup and rules. Lua runs at setup. During play the native session owns the fields, indexes, decisions, actions and journal.

**Inventory example.** The examples on this page use the library to define a pack, a gear slot and a two-round loan. The library supplies ordered collections, relationships, transfers and deadlines. The game chooses what each collection holds, how long a loan lasts and where an item goes when it expires.

[Declare targets and selections](targets.md) to derive command routes, candidate queries, suspension and revalidation from the same bindings. The [courier example](../../../examples/strata/courier/dispatch.lua) uses this public API without a separate input compiler.

## From one declaration to play

### Use a bounded action

The [two-hit example](../tests/features/intervention/proposals/contract_damage_shield.lua) declares the bounds on Damage once. With `S = require("lua.standard")`, `a = S.Author` and a recipient reference in `target`, the operation and its uses look like this.

```lua
local Damage = S.Action "Damage" {amount=S.Parameter.integer(0,9)}
local damage = Damage:operation(function(input)
    return {
        apply={a.set(target,"health",a.sub(a.get(target,"health"),input.amount))},
        result="int", value=input.amount,
    }
end)
local Attack = S.Concept "Attack" {hits=S.Parameter.many(Damage.check)}
local strike = Attack "Strike" {hits={Damage{amount=2}, Damage{amount=5}}}
local game = S.Catalog()
local attack = damage:command(game,"Attack",strike,"hits",function(hits)
    return {a.set(target,"total",a.add(hits[1],hits[2]))}
end)
```

Include `attack` in the definitions and compose the `damage` fragment before `game:compile`. The command captures one return per use in declaration order. An independent before rule may amend the amount. The requested and amended arguments must both fit the original range. The family retains each application site and the proposal retains the actual result. A reduction to zero still completes. A veto follows the ordinary intervention policy.

This convenience form handles direct uses of a single family with required bounded integer arguments. Use explicit composition for setup values, payment, multiple output roles or mixed families. A fixed value on a use creates no player prompt.

### Declare finite inputs

[Transfer](../../../tests/integration/transfer.lua) uses two typed list queries and an ordered set of integer services.

```lua
local transfer = S.TargetsAction("Transfer", {
    {name="crate", query=Crates},
    {name="bay", query=Bays},
    {name="rate", options=S.Options{7,0,3}},
})
local run = S.TargetsExecute(transfer, {apply=deliverySteps})
local reachable = S.TargetsPossible(transfer, "admission", {bay=a.ref(5)})
local deliverable = S.TargetsPossible(transfer, "execution", {bay=a.ref(5)})
```

Compose `run` and the referenced queries. Bays declares `crate:ref`, so Strata supplies the chosen crate. Source queries may depend on any earlier named inputs of matching type. Use `accepts` for a boolean query over a proposed reference and earlier inputs. An integer slot can use a boolean `when` query with an explicit `otherwise` value. An empty option set has no completion. Zero is a supplied integer.

| Question | Public path |
| --- | --- |
| What can be explored next? | `S.TargetsChoices(session,actor,transfer,{},bindings)` returns a name and the current values. |
| Which complete proposals can the host present? | Pass the Action handle to `S.Route` and call `route:candidates(session)`. The host controls visibility and reference translation. |
| May this actor declare the full input? | Query `transfer.admitted`. The optional `admission` predicate and outcome gate apply here. |
| Is any completion admitted? | Use `S.TargetsPossible` with `"admission"` and any fixed bindings. |
| Can any completion perform the underlying operation? | Use `"execution"`. Each trial checks the declared domain and applies the actual synchronous body under rollback. The first success stops the search. |

Keep final restrictions in `apply`. Command-only `snapshot` bindings and `commit` steps surround the body during play. They do not run in an underlying trial. A rule can therefore look for replies without consulting its own terminal gate. Nested choices, budget exhaustion and evaluation faults are errors. Use the existing target and timing plans for deferred input. Sparse alternatives expand at assembly, so large Cartesian products can reach the [program limits](api.md#limits). An arbitrary Lua validator cannot supply a searchable domain.

An action cannot ask whether it can execute from inside its own trial. For example, if `Send` calls `Ready` and `Ready` tests `TargetsPossible(send,"execution")`, the diagnostic shows `Send.execute -> Ready -> Send.execute`. Put the condition shared by both in a separate query. [Fixed routes and immediate reactions](../tests/features/targets/contract_action_cycles.lua) participate in this check. Queuing a later action is safe. Resolving it while the first action is active checks the actual call stack.

### Compare positions and decide outcomes

[HistoryKey and HistoryVisits](../tests/features/history/contract_observation.lua) compare a declared projection with recorded samples. Use `identity` for one reference, `sequence` for ordered references, `set` for distinct references or `multiset` for unordered references with multiplicity. A grouped key uses `each` and a `parts(group)` function. Its group identities delimit observations and must be disjoint from observed members. A fixed leading `subject` may identify the active participant. Compose both queries. Record the key at the game’s sampling boundary, specify the sample event and argument, and supply any index or reset boundary. The count includes the current observation once. [Chess2](../../../examples/chess2/rules/repetition.lua) samples the position that each move leaves.

[MatchOutcomes](../tests/features/match/contract_outcomes.lua) evaluates ordered conditions and returns the first reason's index or zero while open. Each entry names a reason and may supply a zero-argument winner query. A boolean query reason supplies its own condition by default. With `exhausted=action`, the builder defines the named reason query from its `when` condition and absence of an executable reply. Pass the result to `TargetsExecute` as `outcome`. A successful action already proves that it had a completion, so its execution gate can skip its own exhaustion test. Other endings still block it. Read `S.MatchInspectResult(session,result,actor)` for the reason and winner. Use the existing staged match policy when a decision must be stored and published at a clock checkpoint.

## Composing declarations

The [courier game](../tests/features/match/participants/couriers.lua) deals six parcels among three seats. Two couriers on the map can respond. A private choice decides which parcel changes hands. The courier leaves the map on scoring, before the result is decided. One roster supplies all three decisions.

| Pass this declaration | To this consumer | What follows |
| --- | --- | --- |
| A participant roster | Priority or a stack | Use currently eligible responders. |
| The same roster | Selection, distribution or a result | Use registered membership in seat order. Supply an explicit list query to choose a different group. |
| A clock beat | Priority and an allowance | Both use the same published opening. Priority can store its state on the clock subject. |
| A clock and pending view | Match installation | Include the declarations before guarding commands and derive the work hold and priority inspection. |
| A quantity or resource | A condition reader, settlement watch or score | Read its declared field, including any custom field symbol. |
| A publishing quantity or a condition | A settlement's `on` list | Observe its change fact and take the subject from that fact. |
| A settlement | A result's `on` checkpoint | Wait for the outer settled fact. |

For example, this game chooses the moment when a delivery earns the win. The rulebook composes `points` and `cleanup`, then passes `win` to the match.

```lua
local points = S.Quantity.define("Points")
local finished = S.Condition.define("Finished", {
    where = function(read) return a.both(read(map.field), a.lt(0, read(points))) end,
})
local cleanup = S.Settlement.define("ReturnHome", {
    scope = board, condition = finished, on = {points},
    treatments = {{
        name = "Depart", where = function() return true end,
        apply = function(who) return {shift.despawn(who)} end,
    }},
})
local win = S.Prefabs.scoreVictory("Result", {
    players = players, score = points, threshold = 1, on = cleanup,
})
```

Use `on=points` to check the result immediately on a published adjustment. A direct `points.write` inside a batch is silent. Check the result explicitly at the batch boundary or subscribe to the enclosing settlement. A condition publishes only when its `observe` operation detects a change. Last standing also accepts a condition directly as `eliminated` or `also`.

An ordinary rulebook action fragment, including a transfer, carries `allowed(...)` and `invoke(...)` for the same arguments. For example, a [deal](../lua/standard/membership/deal.lua) checks and invokes its transfer through the same declaration. A [grid move](../tests/features/space/grid/spatial_membership.lua) also carries `destinations(subject, candidates)` and `to(subject, cell)`. The zone and movement operation stay bound together. These calls preserve the original rules for exports and intervention.

A grouped query stays private to the rulebook by default. To expose a derived result to ability authors, use `group:query("Size", "", "int", a.count(items()), {public=true})`. The source collection keeps its own visibility. [Example and checks](../tests/features/authoring/catalog/definitions.lua).

## Ability lifecycle and timing

Define a timing vocabulary once. Each name in `T.library(profiles)` gets a detached `Timing` record. A requested profile also gets an ordered, short-circuiting predicate. A pending question closes ordinary requests. The same predicate powers projection and command admission.

```lua
local T = require("lua.standard").Timing
local a = require("lua.author")
local source = a.arg("source")
local profiles = {
    Inspect = T.define {
        activation = T.Requested, execution = T.Immediate,
        interruption = T.Exclusive, params = "source:ref",
        allowance = { a.eq(source, a.actor()), a.get(source, "ready") },
    },
}
local inspect = T.request("InspectNow", profiles, "Inspect", {
    controller = a.actor(), proc = "Award", args = { a.empty() }, link = source,
    slots = {{ name = "recipient", items = function() return a.list(a.ref(2), a.ref(3)) end }},
})
```

Compose `T.library(profiles)` with the rulebook and add `inspect` to its definitions. The [runnable example](../tests/features/timing/execution/ability_timing.lua) supplies the fields and procedure. Read `s:record("Timing","Inspect").query` or call `T.allowed("Inspect",source)` in a rule. This answers the timing question only. Payment, target and other game checks still belong to the full declaration.

* `T.admit(profile,spec)` is the trusted step for a request already checked or an earned event. It enqueues once, fills named target slots on that occurrence and calls the supplied outcome steps. Supply `work` in place of enqueue arguments to admit a newly created copy. A `committed(work)` builder can publish the exact admitted identity. A `cancelled(work)` builder receives that same identity when admission itself cancels the still-matching item. External withdrawal or a rewrite does not run that callback. Use `kind="event"` in `slots` to ask for an occurrence between entity selections. Its `items(work,targets)` and `accepts(event,targets)` expressions receive the preceding entity selections. Entries in the separate `events` list still run first. A withdrawn or rewritten occurrence cannot receive a late answer. `T.resolve` runs ordered requirements and optional target checks before choosing one of `apply` or `invalid`, then runs shared cleanup.
* Queued work is open to responses. Immediate work is exclusive. A trusted `a.exclusive(steps)` protects input in nested calls, including after restore. An interrupt receives a blocked verdict with reason `exclusive choice`. The decision owner can still answer. Inspect `a.protected_choice()` without mutation.
* [T.events](../tests/features/timing/reactions/timing_events.lua) takes named channels with a profile, listeners, a typed capture fact and delivery steps. Compose it after assembling the publishers. It waits for grouped publication, drains Immediate waves before queued admission, and revisits work earned during delivery. The pass limit bounds the loop. A listener can supply a `guard` expression to skip capture.
* For fresh work, `represented(work)` supplies steps after enqueue and linking, before the first target choice. Use this for visible membership and provisional priority. The hook must leave that work pending under the same operation. `committed(work)` runs after successful selection. A suspended occurrence has a work identity even before it has an earning receipt.
* Entity and event offers from `T.admit` identify their exact work. [Transferring authority](#transferring-authority-during-target-selection) covers separate policies for the current answer and subsequent choices.
* For a fresh event admission, pass the earning occurrence as `activation` to `T.admit`. At commitment the engine records the link. `T.activation(work)` looks it up by work identity and returns `a.opening()` if absent. Check the expected fact with `a.is_event` before reading its fields. Copying arguments alone gives the copy no claim on that occurrence.
* To keep the participants as well, supply `earning={binding=memberId,source=sourceId,subject=subjectId}` alongside `activation`. All three values are historical identities of type `id`. They can outlive the corresponding entities. `T.earning(work)` returns the indexed receipt or `a.opening()`. Trusted Lua code can use `T.inspect(session,actor,work)` to read the binding, source, subject, original controller at enqueue, cause and receipt. The controller on `Timing.earned` is a historical `id`. Read `session:work_control(work)` for later handoffs. It returns `nil` for a copy or other work without this evidence.
* `T.source(AbilitySource,{event=Played,by="work",field="card"})` defines a query from work to a live optional reference. An earned reaction uses its own recorded source. A declaration supplies its Card. A copy has no such link of its own unless the game publishes one. A retired source leaves its historical identity on the receipt.
* `T.sources` implements `State / Maintained / WhileApplicable` by filtering live source bindings when queried. With the same specification, `T.members` returns the matching member identities in source order, keeping the first occurrence of each member. Use this when one source can supply multiple distinct contributions. `T.transform` uses the standard replacement procedure for `Proposal / Transform` with an affected chooser and once-per-binding consideration. See standing properties and HP proposals.

The default resolution dispositions distinguish `invalidated` when requirements fail before application and `failed` when an attempted effect does not complete. Both are recorded even if their optional game callbacks are omitted. The [loop example](../tests/features/outcomes/grouping/loop_outcomes.lua) uses `a.work_is` to apply separate policies after work finishes. A recovered issue can coexist with a successful resolution.

For an effect implemented by a single direct Ability call, pass its name as `effect` and the desired recovery steps as `failed` to `T.resolve`. The resolver tests direct completion, so another use of the same Ability cannot hide failure. A failed requirement runs `invalid`. Both branches run `cleanup`. See Quali resolution.

Keep the event returned by `a.enqueue`. Rules can test `a.work_is(work,"failed")`, get the final event with `a.work_end(work)` or expire a pending entry using `a.expire_at(work)`. Trusted hosts can inspect [the full status](api.md) with `session:work_state(work)` even after the entry leaves the queue.

### Keyed reactions and limited replacements

`T.channel(name, profile, {params="recipient:ref cause:event"})` declares one payload for capture and delivery. Supply a listener with `channel:listen`. Its `arguments` function returns named fields, for example `{cause=cause, recipient=player}`. Register each member key with `channel:route(key, name, steps)` and pass the channel to `T.events`. The handler receives the declared fields and a `capture:event` receipt. It must admit or lapse that receipt exactly once. The [routed review](../tests/support/channel.lua) covers a private prompt, invalidation by another action, and replay. `T.inspectCapture` returns the frozen values under `inputs`.

`T.replacements` manages integer proposals on a target. The game supplies the actions, live members, key lookup and chooser. A rule can use the current `amount`, `target` and member `item`.

```lua
local rules = T.replacements("Voucher", {
    actions={ship}, chooser=a.get(target,"customer"),
    bindings=a.lookup("shipment",target),
    key=function(item) return a.get(item,"offer") end,
})
local info = rules:add(ship, 1, {value=a.div(amount,2), optional=true, uses=1})
local fragment, methods = rules:compile()
```

Here `ship` is an Action symbol, `target=a.arg("target")` and `amount=a.arg("amount")`. Compose the fragment and invoke `methods[ship.name]` with the affected entity and amount. Only registered actions have a method. A decline records the decision and preserves the use. `T.remaining(session, member, info)` reports the uses of that physical member. See [two independent vouchers](../tests/support/replacement_members.lua). For other proposal shapes use `T.transform`.

See [pending work and copies](targets.md#selecting-pending-work) for named bindings, intervention authority and selection lifetimes. A clock reader can use `S.Time.transition(session, clockName, event)` for the source and destination names and the previous snapshot event. The reader checks the declared signal of that clock.

### Tracking reactions through a choice

Compose `T.library{}` with the scheduler. For one admission per captured reaction, set `admission=true` on the channel and pass the receipt into `T.admit`. The capture identifies a particular listener's reaction. The cause identifies the original event, which may have many listeners.

```lua
channel.admission = true
channel.deliver = function(read, receipt)
    return {T.admit(profile, {
        proc="Route", controller=read("recipient"), args={a.empty()},
        activation=read("cause"), capture=receipt,
        slots={{name="destination", items=destinations}},
    })}
end
```

If eligibility has expired, return steps that execute `T.lapse(receipt)` instead. A missing or duplicate claim rolls back delivery. During queued admission, newly earned Immediate waves finish before the next sibling. The scheduler keeps the older queued siblings ahead of new queued arrivals across a suspended choice. When the scheduler becomes inactive, it closes the remaining tracked captures as stopped.

Use `T.capture(work)` in a rule to find the capture or `a.opening()` if absent. The native queries `Timing.by.capture` and `Timing.rejection` find the claim by capture and the rejection by work. A trusted host can call `T.inspectCapture(session, actor, receipt)` for the current status.

| Status | Meaning |
| --- | --- |
| `captured` | Waiting for delivery. |
| `targeting` | Work exists and admission is still open. |
| `admitted` | Targeting and commitment succeeded. Read `progress.status` for the work's later fate. |
| `rejected` | Admission failed after work was created. A rewrite may still resolve on the same work identity. |
| `lapsed` | Game policy declined delivery before creating work. |
| `stopped` | The scheduler closed before delivery. |

The [routing test](../tests/features/queue/control/capture.lua) compares cancellation before and after commitment. The [wave test](../tests/features/timing/execution/admission_waves.lua) restores a nested question and checks ordering and rollback.

### Transferring authority during target selection

An open timing profile permits a game to define an interrupt. The following example explicitly lets the chooser delegate the existing offer and its frozen candidates. A game with private information must check that the recipient may see those candidates.

```lua
D.interrupt("Delegate","work:event request:event recipient:ref",T.transfer{
    authority="choice", proc="Award",
    work=a.arg("work"), request=a.arg("request"), recipient=a.arg("recipient"),
    allowed=a.eq(a.actor(),a.chooser()),
})
```

Use `offer.work` and `session:event(offer.id)` from the trusted host. The interrupt checks the active request, the associated work, its live procedure and the required `allowed` policy. An exclusive choice blocks interrupts. A veto in the same input rolls back all changes.

| Authority | Who answers the existing offer | Who controls the work and subsequent slots by default |
| --- | --- | --- |
| `"choice"` | Recipient | Existing controller |
| `"control"` | Existing chooser | Recipient |
| `"both"` | Recipient | Recipient |

The slot's `chooser` overrides the admission's `chooser`, which defaults to the work controller when that slot opens. Strata captures supplied entity targets once before the first slot opens. They belong to the controller at admission unless the author supplies a different `intentBy` reference. Only the matching chooser can use them.

For entity slots, `items(targets,controller)` runs when offering and rechecking. For event slots, `items(work,targets,controller)` builds the offer and `accepts(event,targets,controller)` tests the reply. The controller expression always reads the current work. A handoff preserves the offered options. If an answer is no longer legal, admission follows its cancellation policy. See [the independent scenarios](../tests/features/timing/execution/timing_authority.lua) and [stale request checks](../tests/features/timing/execution/ability_timing.lua).

Use `local lead = S.Targets.bind("lead", people)` followed by `S.Targets.bind("peer", people, {exclude=lead})` for two distinct subjects. Exclusion preserves the original viewpoint. Use `anchor` when the second range should instead originate at the first selection. For independent pools the first offer leaves at least one distinct second candidate. [Pair projections](../tests/features/targets/assignment/contract_target_exclusion.lua).

If a later target depends on two earlier answers, the planner checks that the same assignment satisfies both dependencies. For example, a destination can be anchored at the first target while excluding the second. The [paid example](../tests/features/targets/assignment/contract_target_joint.lua) checks 256 pairs of starting pools. An impossible request leaves the balance untouched. Eligibility can still change during payment or while a prompt is open.

### Choose a refinement from a work input

Use a registered parent filter for a binding. Both branches of a policy must refine that same filter. In the [room example](../tests/features/targets/bindings/contract_target_policy.lua), a valid pass lets the visitor choose any open room. The ordinary choice is a public room.

~~~lua
local policy = S.Targets.refinement("Pass", {
    base = open, input = "pass", test = access,
    yes = open, no = public,
})
local linked = S.Targets.link(scope, bound, selectors, {
    [open] = {policy = policy, printed = false},
})
~~~

The boolean Query receives the declared work input. Its optional `preview` expression supplies the value for discovery and command checks. The work receives `value` at commitment. Prompts, copied work, retargeting and resolution consult the input on the occurrence. They still test the live candidate. Supply the linked target to `Targets.define` and compile the symbol catalog to install its queries. A custom population cannot replace the policy filters.

The `printed` decision records the authored branch for inspection. In a published input, `selector` names the common parent, `printed` names the original filter and `policy` identifies the TargetPolicy. Use the actual choice query to answer who qualifies now.

## Retarget an ordered selection

Use `require("lua.standard").Selection.Retarget.define(name, spec)` to change a reference inside an existing pending list. One binding describes each eligible procedure. The rulebook chooses the binding key, authority, and what the complete amended selection must satisfy. The [delivery test](../tests/features/targets/bindings/retarget.lua) transfers a buried copy to another dispatcher and checks both stops against the new controller's territory.

```lua
local edit=Retarget.define("Reassign",{
    key=function(work) return 1 end,
    authorized=function(cause,work) return a.eq(a.actor(),a.owner_at(work)) end,
    distinct=true,
    entries={{key=1,proc="Deliver",field="stops",
        valid=function(work,proposed,read,controller)
            return a.invoke("CanDeliver",controller,read("weight"),proposed)
        end}},
})
```

Compose `edit` into the book. The generated action and `Reassign.allowed` accept `work:event from:ref to:ref`. Both evaluate the current binding and controller. `spec.requires` accepts additional action requirements. `spec.settle` selects ordinary unavailable-action treatment inside a chain. The lookup `Reassign.current(work)` returns an empty list for inactive work and unsupported procedures. A matching reference is replaced in every slot, in order. With `distinct=true`, the destination must be absent from the original list.

A pending selection can outlive one of its members. Strata checks the proposed list for retired identities before calling the rulebook's `valid` predicate. An edit that leaves a retired member in another slot returns `illegal replacement target` and preserves the original list.

When using `S.Timing.resolve{targets=..., check=..., ...}`, supply the frozen reference list in `targets`. Strata checks that each member is still live before running `requires` or `check`, since either can read target fields. A retired member takes the `invalidated` path and runs the declared invalidation handler and cleanup once. The original list remains available as evidence. The rulebook still checks eligibility, including whether a live entity left and returned.

The procedure writes only the named field after validation. `Retarget.changes(session,actor,"Reassign",work)` returns chronological receipt identities, old and new references, before and after lists, the intervening work and the affected controller. The history remains available after resolution. An action invoked directly by a command has no intervening work. Use `spec.receipt` to give the change fact a game-specific name.

### Inspect resolution admission

`Timing.resolver` builds a procedure and a read-only query from the same checks. Install both definitions. Use the supplied `read` to access the current arguments and `controller` to evaluate the authority of the work, including after a handoff.

```lua
local T = require("lua.standard").Timing
local deliver, preview = T.resolver("Deliver", "weight:int stops:list", {
    admission=function(read, controller)
        local stops = read("stops")
        return {
            complete=a.eq(a.count(stops), 2), targets=stops,
            check=function(stop)
                return a.both(a.eq(a.get(stop, "zone"), a.get(controller, "zone")),
                    a.lt(read("weight"), a.get(stop, "capacity")))
            end,
        }
    end,
    apply={a.set(a.nth(a.arg("stops"), 2), "delivered", a.arg("weight"))},
})
```

Query `session:query(actor, preview.name, {work})`. Compare the result with `T.admission` constants. An absent or mismatched entry returns `unavailable`. The optional `source` and `complete` gates can return `source` and `waiting` respectively. Retired targets, failed `requires` or a failed per-target `check` return `invalid`. Only `ready` passes all current gates. Put any reads that require complete, live targets in `requires` or `check`.

A preview neither spends resources nor runs the effect. It can change after a response. At resolution the procedure checks again and follows the normal invalidation and cleanup path on failure. The rulebook chooses which results to publish. The [delivery test](../tests/features/targets/bindings/retarget.lua) exercises a buried copy, a controller change, recovery and retirement.

## Editing a pending Program

Use [S.Program](../lua/standard/program.lua) when a queued occurrence can replace or extend its effects. The game supplies a list parameter on its resolver, identifies the authorized editor and registers restricted, void Ability definitions at setup. The native queue holds references. The game can change the sequence without executing new Lua code during play.

```lua
local program = S.Program.define("Pulses", {second, blocked})
local run = program.attach(1, "Sequence", "parts", first, {
    base={unit}, work="unit:ref parts:list",
})
local steps = S.Timing.resolve{
    apply=run.apply, completed=run.completed, invalid={},
}
```

Give each independently authored fragment its own declaration. The generated `.run` procedure preserves that identity in `SymbolProgram` and on its retained invocation. An effect supplied without a declaration inherits the enclosing operation’s owner for that installation. Reusing the template leaves the original effect unchanged.

Use the resolver's signature for `work`. Strata supplies arguments in fragment order by matching parameter names and types. A live reference can supply an identity. Supplying an identity to a fragment that needs a live reference fails at setup. For a custom mapping, supply explicit `args` instead of `work`.

Compose the library with the game after attaching its resolvers. Install the base and fragment definitions too. Each fragment uses the same typed signature as its peers. The base can take different arguments. Each invocation gets fresh locals and a direct completion check. Unavailability stops the remaining sequence and reports failure. An optional live `active` condition can skip execution after terminal settlement.

Initialize the list with the base template reference, whose `program.field` is zero. Assign permanent template references positive keys in fragment order. Keep these keys immutable. Call `program.bind(work,proc,slot)` after admission and again for each new copy with its inherited sequence. The rulebook checks authority and `program.supports(key)` before invoking `program.edit(key,work,part,replace)`. A true flag replaces the sequence, false appends. Only a changed sequence emits a receipt.

Read `Pulses.initial` or `Pulses.current` by work identity. The current query uses the newest indexed change, falling back to the binding. For a full chronological account use `S.Program.changes(session,actor,"Pulses",work)`. Each change identifies its cause, part and before/after lists. The [independent example](../tests/features/queue/programs/program_composition.lua) includes copy, redirection, unavailable fragments, a shared local name, suspension and replay.

## Participants and eligibility

```lua
local S = require("lua.standard")
local a = require("lua.author")
local pilots = S.Participants.define("Pilot", {
    seats = {3, 1, 2},
    eligible = function(seat) return a.get(seat, "enabled") end,
})
local players = pilots.eligible()
```

Compose `pilots` once with the setup. The game allocates stable seats and defines the `enabled` field. Test membership with `pilots.member(subject)`. Trusted rules use `pilots.members()` for declared order, `pilots.from(seat)` for rotated order and `pilots.canAct(seat)` for current eligibility. Omit `eligible` to allow every member. The second return value of `definitions:participants` is the members query. It carries the same `eligible`, `from`, `next` and `canAct` calls. Passing a query explicitly always requests that query's list. Supply arguments before passing a parameterized query.

`Pilot.next(seat)` starts after the given member and wraps. With seat 1 disabled, seat 2 follows both seat 3 and seat 1. A sole eligible participant succeeds itself. An outsider cannot anchor either traversal. An empty eligible order rejects a handoff. The [participant test](../tests/features/match/participants/participants.lua) keeps ownership intact through delegation and restore.

## Required and optional input

Questions require an answer by default. Wrap a direct prompt or offer in `a.may` to allow an explicit decline. Only the supplied branch can read the answer. A zero bid runs that branch.

```lua
a.may("amount", a.prompt("bid", a.controller(), 0, 4), {
    a.emit("Bid", a.var("amount")),
})
```

Use `session:pending(actor)` to read the chooser's current request. Its `requirement` is `"must"` or `"may"`. Supply a value with `session:answer(actor,request,value)` or pass with `session:decline(actor,request)`. Both validate the current chooser, request and revision. [The auction](../tests/features/player/prompts/yield.lua) tests delegation, nested input, rejected resumption, save and replay.

Use `a.forced(a.prompt("fixed", chooser, 0, 0))` when policy can answer a mandatory question with exactly one legal result. Native execution records both the request and the chooser’s answer without waiting for another command. A wider range or multiple entries still require input. An optional offer always allows refusal, even with one entry.

An optional numeric prompt with an empty interval (`min > max`) reports `declineOnly=true`. The viewer can disable acceptance without another lookup. Required numeric prompts and empty item lists still reject an empty offer.

`S.Selection.confirm(prompt,chooser,key,available)` builds a boolean local for a yes or no decision. Supplying 1 sets it to true. Declining leaves it false. Supply a boolean expression as the fourth argument to enable acceptance only when it holds at the prompt. Quali replacement decisions and optional Abilities share this policy.

## Filters and history

### Find things by concept

Use `Std.Filter` inside a rule to get a list of matching live instances. For example, a game that defines Enemy as an opposing permanent can ask for all enemies or just the structures.

```lua
local filter = Std.Filter
local Enemy = rules:concept("Enemy", {
    extends = Permanent,
    requires = Opposing,
})

local enemies = filter(Enemy)
local towers = filter(Enemy, Structure)
```

Here `rules` is a `Std.Definitions()` group. Permanent and Structure are concepts. Opposing is the game's relation from a player to a permanent. Strata supplies the acting player to that relation. An individual check such as `Enemy(unit)` uses the same definition. Changing the parent to Combatant restricts both lists and the individual check.

| In a concept definition | Meaning |
| --- | --- |
| `extends = Permanent` | Every instance must be a Permanent. The concept inherits that type. |
| `requires = Opposing` | The subject must satisfy this concept or relationship. |
| `excludes = Hidden` | A match for this concept or relationship disqualifies the subject. |
| `where = function(unit) ... end` | Supply an additional game-specific test. Use this for a different perspective or a more complex condition. |

Parent membership is checked first, followed by the requirement, exclusion and custom test when present. Each named condition accepts one declaration. Inspect these roles through `Std.DescribeSymbol(session, Enemy)`. A call inside a custom test alone establishes no subtype.

Each additional argument to `filter` is a concept, relation or condition that must also match. Plain predicates start with the live world in instance ID order. An indexed relation such as `filter(Controls)` uses its members. An existing named selection such as `filter(Hand, Spell)` keeps its order and uses the actor for its ordinary context. If a selection needs a different origin or source, pass them to the selection explicitly.

The same question on a trusted running match returns a detached array of instance IDs.

```lua
local enemies = session:filter(player, Enemy)
local towers = session:filter(player, Enemy, Structure)
```

Use the [player surface](players.md) to decide what a participant can see. See the [three-player example](../tests/features/selection/contract_world_filter.lua) for declarations and live checks.

### Ask about a group or its history

Name the period once using the game's own events. Use the same condition to ask several questions.

```lua
local filter, did = Std.Filter, Std.Did
local Turn = Std.Period(BeginTurn, EndTurn)
local attacked = did(Attack, Turn.this)

local anyAttack = did(Enemy, Attack, Turn.this)
local attackers = filter(Enemy, attacked)
local idle = filter(Enemy, Std.Without(attacked))
local lastTurn = filter(Enemy, did(Attack, Turn.previous))
```

| Question | Rule expression |
| --- | --- |
| Is there an opposing structure? | `Std.Any(Enemy, Structure)` |
| Did no enemy attack? | `Std.None(Enemy, attacked)` |
| Did every current enemy attack? | `Std.All(Enemy, attacked)` |
| How many different enemies attacked? | `Std.Count(Enemy, attacked)` |
| Which non-structure enemies attacked? | `filter(Enemy, Std.Without(Structure), attacked)` |
| Which enemies attacked and blocked? | `filter(Enemy, attacked, did(Block, Turn.this))` |

`Any`, `None` and `Count` also accept a list expression such as `attackers`. `All` asks whether there are zero exceptions. On an empty population, `All` and `None` are true, `Any` is false and `Count` is zero. A direct `Did(Enemy, Attack, Turn.this)` can stop at the first qualifying enemy.

**Who counts.** The game chooses the event's subject once. For example, `local Attack = Std.Symbol("Fact", "Attack", {subject = "source"})` goes with `Std.Fact(Attack, "source:ref target:ref")`. If the fact stores `source:id`, add `identity = "id"` to the symbol. Strata uses that participant even when someone else issued the command. Two attacks by the same enemy produce one matching enemy. A named selection keeps the order and multiplicity of its source.

**When membership is tested.** Enemy means an enemy now. Changing control changes the result. A departed unit stays in history and leaves the live population. Use [occurrence predicates](#nested-history-intervals) for field values at the time of an attack.

**When events count.** For alternating opening and closing events, `Turn.this` matches only during the active turn. `Turn.previous` uses the latest completed turn, including between turns. Omit the period for the whole match. Passing an explicit `nil` is an error. `Std.HistoryCurrent(BeginTurn)` keeps its separate meaning of “since the latest opening”, even after a close.

A trusted host can ask `session:filter(player, Enemy, attacked)` for IDs. This needs retained occurrences and boundaries for the match. If a compact game keeps only summaries, define a rule query with the same condition so Strata can plan the required history. See the [live and historical questions](../tests/features/selection/contract_questions.lua) and [retention checks](../tests/features/selection/contract_question_history.lua).

### Name a selection for reuse

To reuse a condition in a named selection, write `Std.SelectionFilter("Attackers", Enemy, {requires = attacked})`. The catalog retains links to the event and its boundaries.

Use `Std.SelectionFilter` when a choice, target or historical condition needs a named population and a matching one-subject test. It accepts a concept or relation directly, as well as a zone, typed list query, projected footprint or existing selection. A global filter such as the list of players still works when a trigger's source has left play.

```lua
local Filter=S.Selection.filter
local enemies=Filter("enemies",V.Arena.members,{
    relation=V.Enemy,relativeTo=V.Field.Controller,
})
local lastTurn=S.History.previous(Event.TurnStart,Event.TurnSettled)
local attackers=Filter("enemyAttackedLastTurn",enemies,{
    record={event=Event.AttackDeclared,during=lastTurn},
})
```

Use `attackers(origin)` for the list or `S.Selection.candidates(attackers,origin,origin,item)` for a direct check. Compose each filter's `:build()` once, or register it in the selector catalog compiled by `S.Selection.compile`. Only adding a selection asks for input. The standalone example uses the same filter with Target, Select and DamageEach.

The event declares the indexed subject argument, or the filter supplies `by`. A reference uses the entity directly. For historical identity arguments declare `identity="id"`. With two arguments to `History.previous`, opening and closing events must alternate. The last completed interval excludes the current open interval. Counts use the event argument index. Quali records an Attack on commitment to the Stack. A preview, a copy or damage by itself earns no such record.

#### Nested history intervals

If a visit can contain another visit of the same kind, have the close record its own opening as an event argument. Use `S.History.previous("Begin","End","opening")` when the closing fact is `End(opening:event)`. The third argument tells Strata where to find the paired opening. Without a matching close the interval contributes no occurrences.

When you already hold both event handles, supply `during=S.History.interval(start,stop)` to `History.query` or `History.occurred`. The interval excludes the start and includes the stop. Equal or reversed bounds give no matches. The [interval test](../tests/features/history/projection/history_intervals.lua) checks both forms after later activity, restore and replay.

A filter tests current membership first. To ask who was on the opposing team **at the time of the attack**, put the comparison inside the record predicate. Start with the roster so that former opponents are still candidates. This example uses a game where different teams are opponents.

```lua
local hostileAttacks=Filter("HostileAttacks",Units,{
    record={
        event=Attack, during=lastTurn,
        where=function(row,unit,origin)
            return a.negate(a.eq(row:at(unit,Team),row:at(origin,Team)))
        end,
    },
})
```

`row:field(key)` reads a published argument. `row:work()` follows the occurrence to its resolving work. `row:at(subject,field)` projects a stored field at the occurrence. If a projected subject did not exist yet, that occurrence cannot satisfy the predicate. A matching hit ends predicate evaluation. For the open interval use `S.History.current(RoundStart)`. See the [team change test](../tests/features/history/projection/contract_temporal.lua).

Use `Filter("Tools",people,{via=Storage})` to traverse a zone, indexed relation or ordered query for each person. Private intermediate filters can stay local. The result preserves parent order and then member order, keeping each identity once. A filter over an anchored query can use `origin=true` to anchor on the acting subject. See the [inventory test](../tests/features/state/membership/relationships.lua).

For a rule with one known subject, `S.History.occurred(record,subject)` uses the same record constraint. For reductions, `S.History.query` accepts `by`, `match` and `during` to narrow the interval before evaluating a sum or distinct list. Simple existence uses indexed counts. Predicates and reductions that enumerate a window have the engine's 65,536 occurrence limit per selected bucket.

## Scoped takeback

A takeback restores a local change while preserving independent later actions. Declare what counts as local, then compose the scope with the game. This example assumes an existing Arrange command and a hand list on the acting player.

```lua
local sorting=S.Takeback.scope("Sorting",{
    commands={"Arrange"},
    changes={{subject=a.actor(),orders={"hand"}}},
})
local undo=D.command("UndoOrder","",{sorting:undo("Arrange")})
local game=S.compose(setup,sorting,{definitions={undo}})
```

Compose the scope itself. For a hand-built fragment, declare `takebacks = { Sorting = scopeData }` in place of `records.Takeback`. Read the frozen definition with `session:record("Takeback","Sorting")`. The public record layout and its contribution to the catalog fingerprint stay the same.

Each write must match its declared subject and field. Use `orders` for permutations, `fields` for local quantities such as coordinates, and `facts` for the local facts that may be withdrawn. A matching final state alone is insufficient. An unrelated command, different actor, undeclared write or fact, random draw, choice, or queue operation closes the window. Include priority and information disclosures in authoritative gameplay evidence so the engine can see them.

An explicit request outside the window returns a blocked decision. For reversible gestures, put `scope:inverse("Step",{"dx","dy"})` before ordinary movement. It tries the opposite of the latest Step. If the initial scope check fails, the command continues through normal legality and cost checks. The Quali rule keeps a Step and a Turn independently reversible. Preview exposes `takeback=true` only on a successful correction.

The engine inspects the affected journal suffix. A successful takeback retains audit markers and advances the revision. Rebuilding from accepted inputs can cost time proportional to match length. It fails closed if a surviving input would change its writes or facts. See [ordering and dependency tests](../tests/support/takeback.lua).

## Resolution selection

```lua
local recipient = S.Selection.define("Recipient", {
    params = "owner:ref", chooser = a.arg("owner"), prompt = "recipient",
    items = a.lookup("ready", true), public = true,
})
```

Compose the fragment with the rulebook. Use `recipient.candidates(owner)` to query the pool and `recipient.select(owner)` to request a live reference. The latter builds `a.invoke("Recipient", owner)`. The native session evaluates the distinct pool, suspends for the chooser and validates the answer against both the offer and the current pool. A missing or invalid selection raises unavailability for the enclosing resolution to handle. Use `Selection.choose` for a custom fallback.

A trusted host can inspect `session:record("Selection","Recipient")` for the candidate query, prompt, receipt and indexed `latest` query. The latter takes a work event and returns zero until a valid selection occurs. The receipt names the work, initial chooser and selected subject. Delegation and the actual respondent remain in the interaction journal. [Delegation and invalidation](../tests/features/queue/selection/resolution_select.lua) exercise this contract.

Supply `count` for an exact number or `minimum` and `maximum` for a range. Either form returns a list, even for one item. Only a variable count requires a count prompt. Zero is a completed empty selection when permitted. Each request offers live candidates excluding prior picks. The rule checks the whole selected prefix after each response and publishes one list receipt on completion. Loss of an earlier pick or too few remaining choices fails the selection. Transfer affects the current question only. The default result follows answer order. Use `order="source"` to return the chosen identities in the final candidate pool's order.

For a proposal that needs a single validated local before its intervention point, insert the steps returned by `S.Selection.requireOne("selected", {chooser=player, items=hand, prompt="discard"})` into the proposal checks. Read `a.var("selected")` in the effect. Quali Discard keeps empty, retired and invalidated reasons on Discard itself. This inline form has no separate selection fact.

For one pending occurrence, supply a predicate over work events. This [delivery example](../tests/features/queue/selection/work_select.lua) asks the controller to review work owned by participant 2.

```lua
local review = S.Selection.define("DeliveryPick", {
    kind = "work", chooser = a.controller(), public = true, prompt = "delivery",
    matches = function(work) return a.eq(a.owner_at(work), a.ref(2)) end,
})
```

The result of `a.invoke("DeliveryPick")` is an event. The offer defaults to newest first. Use `order="oldest"` for arrival order. On reply the engine checks the offered identity, pending status and live predicate. A replacement in the same position earns no authority. An optional `onSelected(work, item)` returns steps to run after the selection receipt. Both subject and work declarations accept `forced=true` for required singleton picks. Group selection applies that policy to each remaining pick.

### Inspect or select a set of pending occurrences

For a declared work selector, use the same named filters in a read or an effect.

```lua
local eligible = S.Selection.candidates(jobs, {level=2})
local approved = S.Selection.from(jobs, "dispatch", {level=2, mode="all"})
```

Lower these expressions through the owning declaration. The first returns the current ordered event list without selection authority. The second captures the entire set once without prompting, publishes the selection and applies the selector's policy to each occurrence. Bind the result with `a.let` before iterating it. In the Selection record, `latest(work)` locates a header with a count, even for an empty set. Each `member` fact links that header to one selected occurrence. [Dispatch, inspection and handoff](../tests/features/queue/selection/contract_selector.lua).

### Named alternatives

```lua
local route = S.Selection.options("route", {
    {id="stop", effects={a.emit("Arrived", 0)}},
    {id="deliver", effects={a.emit("Arrived", a.arg("parcel"))}},
}, dispatcher)
```

Only the chosen branch runs. It can use the enclosing program's arguments and ask another question. Omit the chooser to use the selection policy. The authorized player's pending request carries the ordered option IDs. Answer with a one-based ordinal. A trusted host can read `session:record("Selection", "OptionsFor.route")` (or `Options.route` for the default chooser), query its `latest` by work and map the receipt's `selected` ordinal back through `options`. [Nested choice and replay](../tests/features/player/prompts/contract_options.lua).

### Ordering and sampling

```lua
local schedule = S.Selection.define("Schedule", {
    mode="order", chooser=dispatcher, items=a.take(jobs, 3), count=3,
    reveal=function(items) return {a.emit("Shown", items)} end,
})
local audit = S.Selection.define("Audit", {
    mode="sample", items=jobs, count=2, order="source",
})
```

`schedule.select()` orders the entire supplied sequence. The optional count requires that exact size. Strata checks distinct live membership, freezes the sequence before calling the optional reveal steps and checks it again after disclosure and each answer. Any changed sequence invalidates the order before another offer. A sole remaining choice answers automatically unless `forced=false`. Apply the result separately, for example through Quali's prefix routing. The game controls the reveal audience. Use the lower-level `collections.select` when a trusted rule already owns a frozen list of references that must remain live during the prompt.

`audit.select()` samples two distinct identities without replacement. Omit `count` for one reference. Omit `order` for draw order. Sampling uses the session stream, leaves the source untouched and makes no request. The selected fact contains `work` and `selected`. A sample has no chooser. Repeated candidate identities have one chance each. An invalid size fails before any draw. For an inclusive integer range use `a.sample(low, high)`. Use `S.Zone.shuffle` to change a stored order.

An authored effect can also use `S.Selection.from(Open, "reserve", {mode="sample", count=2})`. The catalog compiles the selection from the existing filter. See [one filter for targeting, sampling and deliberate choice](../tests/support/filter_command.lua). The trusted Selection record identifies mode, cardinality, result type and ordering. The [interruption and random stream tests](../tests/features/selection/selection_modes.lua) compare live and frozen offers, probes, rejected inputs and resumed results.

### Distribution and dealing

```lua
local deal = S.Prefabs.deal("Deal", {
    source=deck, destination=hand, recipients=players, perRecipient=5,
})
```

Compose the fragment once. Call `deal.allowed(owner)` for a pure admission query and `deal.distribute(owner)` to deal from that owner's list. Supply a roster expression or parameterless query. The default visits each recipient once per round in roster order. Use `order="blocks"` for consecutive shares. Both take an exact prefix, leave the suffix in place and append through the ordinary transfer with its paired departure and arrival. The prefab checks aggregate capacity and each planned transfer. It requires distinct owned list zones. The enclosing game controls command authority, visibility and any prior shuffle. [Two truck loads](../tests/features/state/collections/distribution.lua) exercise both orders and a late refusal.

Use `S.Distribution.define` for other assignments. Supply `items`, `recipients`, optional `perRecipient` (default one), and `apply(recipient, item, index)` returning steps. The supply and roster are pure list expressions or parameterless queries. Use `params` to accept a previously selected list as in the [lottery](../tests/features/state/collections/sampled_distribution.lua). Optional `requires`, `accepts(recipient, amount)` and `canAssign(recipient, item, index)` check admission, the whole share and the individual assignment. Preflight uses the current state. Delivery freezes both sequences and runs synchronously in an atomic attempt. A later rejection rolls the input back. Resolve interactive choices before distribution.

Inspect `session:record("Distribution", name)` for the query and fact names. Each `.assigned` fact carries the distribution event, one-based index, recipient and item. The `.completed` fact links the same event to the roster, delivered prefix and share size. These are trusted receipts. A player's access still follows the game's projection policy.

## Beats and pending work

Use a beat when a right, reservation or agreement lasts for one visit. The clock already publishes opening events. `clock.beat()` follows each stage transition, `clock.beat("desk")` identifies a particular stage and `clock.beat("service")` can span several stages in an enclosing scope. Read `beat.boundary` in a rule or use `session:query(actor,beat.query,{})` from the host. Zero means that visit has no current published opening. A cross-cutting stage set has no single visit.

```lua
-- Review one delivery at a time while the service interval is open.
local review = S.Prefabs.stack("Review", {
    first=1, participants=eligible,
    beat=clock.beat("service"),
})
local amend = D.command("Amend", "stop:int parcel:int", {
    review.declare("Delivery", a.arg("stop"), a.arg("parcel")),
})
local game = S.compose(setup, {definitions={amend}})
game = S.Match.install(game, "Route", {
    clock=clock, terminal="sent", pending=review,
    open={clock.enter("desk"), review.declare("Delivery", 3, 11)},
})
```

The [shipping desk](../tests/features/match/clock/beats.lua) supplies the clock, eligible seats and Delivery procedure. A declaration checks authority, queues the actor's work and hands priority to the next responder. By default, agreement resolves the newest item and reopens responses if work remains. Stage or scope restart invalidates earlier passes. Use ordinary [priority options](#priority-and-nested-response-windows) for responders, windows, cancellation and return of authority. Use `resolution={order="oldest",mode="all"}` for a pass-controlled drain. Ranked selection remains available through `S.Priority.define`.

Use `review.pass` for the configured command name, `review.canPass()` and `review.canDeclare()` for authority, and `review.refresh()` to reconcile a changed roster. For an automatic queue, call `queue.drain()` in a trusted command or continuation. It selects the oldest live item after every completion and stops when empty. A private choice suspends that same drain. `limit` bounds the number of iterations. `queue.resolve()` processes one item. The game decides who can start either operation.

Both prefabs use `S.Pending.define` over the session's single work list. Two declarations view the same work. Only opt into `public=true` if restricted programs should be able to call `.depth` and `.pending(depth)`. Projection order follows the selected policy. The work record's native depth remains measured from the newest item.

* `S.Pending.items(session,actor,review)` accepts a declaration or name and returns trusted, detached rows with exact work handles, controllers and named inputs. In rules use `review.busy()`, `review.depth()` and `review.pending(depth)`. The host decides which data to disclose.
* `session:work(event).inputs` uses the current edited arguments. `session:resolving().inputs` uses the arguments captured at removal when a resolution is suspended. Check that a resolution exists first. Positional `args` remain available. `session:inputs(row)` names arguments of a matching declared journal entry.
* With `pending="Review"`, the match holds automatic advancement while work remains. A private decision still takes precedence after removal of the last item. `S.Match.inspect` includes the stage and enclosing visits, active holds and the actor's priority rights when applicable. Games can add independent holds for an empty response window.

## Match progression

Install `S.Match` after supplying the stage procedures and gameplay commands. When given a clock or pending declaration, installation adds it once or reuses the identical declaration in the book. Independently built declarations with the same name conflict. A clock declaration supplies the default match scope. A string looks up an already composed declaration. With a clock name supply `scope` explicitly. Ordinary `S.compose` still rejects duplicate records.

Use `clock.at(stage)`, `clock.within(group)`, `clock.enter(stage)` and `clock.advance(manualStage)` in trusted rules. Translate codes and names at setup with `clock.code(stage)`, `clock.stageName(code)` and `clock.contains(group, stage)`. For a planned continuation, `clock.destination(stage, fallback)` projects the selected destination code, including a [deferred return](../tests/features/match/clock/clock_routes.lua). It returns the supplied fallback while inactive or transitioning. Choose a fallback outside the useful codes. Quali Movement supplies its own checks for authority and pending work.

A [relay station](../tests/features/match/participants/match.lua) automatically loads and unloads deliveries. Only the dispatcher can authorize departure.

```lua
local game = S.Match.install(book, "Relay", {
    scope = a.ref(3), clock = "Route", terminal = "done",
    open = {a.invoke("Route.enter.load")},
    hold = a.get(a.ref(3), "delayed"), limit = 2,
    automatic = {{"load", "Load"}, {"unload", "Unload"}},
    released = {{"dispatch", "Route.enter.unload"}},
})
```

The generated `Relay.start` command opens the match once. The game owns who may start it and can supply guards in `open`. Commands in the assembled book receive setup and terminal admission checks. Interrupts run only under the existing input contract. A command added after installation has no match checks.

An automatic step maps a Clock stage to a parameterless procedure. Each step runs inside the native command or answer transaction. The loop rechecks the live stage and hold condition after every step. A question suspends the exact step, including its remaining budget. Exceeding `limit` rejects the current input. Previously accepted inputs remain committed. The default budget is 65,536 steps.

A released step runs once when a trusted rule invokes `a.invoke("Relay.release")` at that stage. The caller must establish authority. In this example the Send command checks the dispatcher. In Quali the Priority cycle establishes agreement. The loop stops at the next released stage even if the last command authorized a different one.

By default each command checks for automatic work after its other rules. Supply `resume={"Send","Clear"}` to restrict those checks to the listed commands and Start. Include every command that can reach or unblock automatic work. This keeps unrelated commands free of extra completion rules and their journal entries.

Use `S.Match.inspect(session, actor, "Relay")` for the stage, state, configured step and current Clock boundary event. The boundary is zero until that visit publishes its beginning fact. Use `session:record("Match","Relay")` for the route and query names. The native status query returns an index into the record's `states` list.

| State | Meaning |
| --- | --- |
| `setup` | Opening has yet to run. |
| `ready` | The game controls the next ordinary action. |
| `input` | A suspended question owns the next decision. Use the viewer's pending request to check answering rights. |
| `held` | The declared hold condition blocks stage advancement. Other commands may address the cause. |
| `release` | A trusted rule must authorize this stage's continuation. |
| `automatic` | Another step is due. Reaching this state outside execution warrants checking the declared resume commands. |
| `complete` | The terminal stage closes ordinary gameplay commands. |

### Match results

Pass a result declaration to `S.Match.install`. The clock must allow entry to its terminal stage from every stage where the result can be decided. In this example `teams` is a participants query and `points` is an integer field.

```lua
local victory = S.Prefabs.scoreVictory("Result", {
    players = teams, score = points, threshold = 10, on = "LegEnded",
})
local game = S.Match.install(book, "Relay", {
    scope = board, clock = "Route", terminal = "done", result = victory,
    open = {a.invoke("Route.enter.race")},
})
```

Score victory ends when any participant meets or exceeds the threshold. Two simultaneous qualifiers require adjudication even if their scores differ. `S.Prefabs.lastStanding("Result", {players=teams, eliminated=out.test})` ends with one survivor or with no survivors. Only a lone survivor wins. Both policies accept an ordered list expression or a parameterless roster query. An empty roster or duplicate participant rejects the check.

Choose when the game has enough information to decide. Call `victory.check()` inside a trusted rule, subscribe with `on="LegEnded"`, or pass a settlement declaration as `on` to wait for its final wave. For several boundaries supply `checks={{name="Full", also=exhausted}, {name="Immediate", on={event="HPChange", when=lethal}}}` instead of a single `on`. Last standing adds the `also(player)` loss predicate only at that checkpoint. Quali can check a Champion immediately while allowing both players to draw before checking Timeline exhaustion.

`victory.active()` tests whether the result is still open. `victory.preview("Full")` predicts the same decision as `victory.check("Full")`. Omit the name for the first checkpoint. Zero means no new decision. For N participants, codes 1 through N refer to positions in the frozen roster. N+1 means the game ended without a unique winner. Use `S.Match.result` with named checks providing `qualifies(player)` and `decide(qualified, players)` to choose other rules, as in the [exact score example](../tests/features/match/participants/match_results.lua).

The first decision writes the result field, enters the terminal stage and runs [terminal cleanup](#settlement-and-replacement-decisions). It then publishes `Result.decided(outcome, checkpoint, players, qualified)`, optionally emits a game fact named by `event` with the outcome code, and cancels work queued by these listeners. Supply `field`, `visibility` and `cleanup` for game-specific storage, exposure and disposition. Trusted scripts should stop scheduling play after the decision.

Use `S.Match.inspectResult(session, "Relay")` for trusted inspection. It reports `ongoing` until publication, then `decided` or `adjudication` with the original roster, qualifying identities, checkpoint name, event and code. Only `decided` supplies a winner identity. Use the game's authorized view for individual players.

### Nested stages and rules shared across stages

Give a structural scope a name and children. A named set can select individual stages and whole scopes across different branches. One stage remains current. Each group compiles to a native routing lookup keyed by the stage code.

```lua
local clock = S.Time.clock{
    name="Route", subject=board, field="stage", sequence=true,
    sets={manual={"load","inspect"}, operating={"leg","dispatch"}},
    stages={
        {scope="run", stages={
            {name="idle"},
            {name="load"},
            {scope="leg", stages={
                {name="depart", from={"load","dispatch"}, automatic="Depart"},
                {name="inspect"},
            }},
            {name="dispatch", released={branches={
                {when=a.eq(a.get(board,"visits"),1), to="depart"},
                {to="done"},
            }}},
        }},
        {name="done", from={"run"}},
    },
}

local allowed = clock.within("manual")
local holds = {jobs=a.both(clock.within("operating"), a.lt(0,a.queued()))}
```

Use `allowed` in a rule and pass `holds` to `S.Match.install`. With `sequence=true` each leaf accepts entry from the preceding leaf unless `from` specifies the complete set of legal predecessors. An edge permits a transition. Only an entry call takes it. A scope or set in `from` covers all its members. Sets can overlap and may select leaves and scopes. The first leaf is the default initial stage. Omitted codes are assigned in order starting at 1, skipping reserved codes. Assign explicit codes where other software relies on their values.

Put a parameterless continuation on a stage with `automatic` or `released`. Use `manual={...}` for a decision that only a trusted rule invokes through `a.invoke(clock.stages[name].manual)`. Manual decisions leave the match in its ordinary ready state when no other hold applies. The separate lists in the relay example still work. A stage may have only one continuation. A fully manual clock needs neither automatic routes nor a dummy procedure.

`Route.in.leg()` and `Route.in.manual()` are generated predicates. `S.Match.inspect` returns `path` from outermost scope through leaf, `groups` for all matching scopes and sets, and `holds` for active reasons in the held state. A single `hold` expression uses the key `default`. The game can expose a private request independently when the state is `input`. Inspect `session:record("Route.groups","operating")` for the selected stages.

[Repeated leg and restore](../tests/features/match/clock/clock_scopes.lua) · [Outcome-dependent continuation](../tests/features/outcomes/grouping/loop_outcomes.lua) · Quali schedule

### Scope visits and continuation choices

A scope gives each visit an identity. Entering `depart` from `load` publishes `Route.leg.entered` followed by the leaf beginning. Moving on to `inspect` keeps that same visit. On departure, `Route.leg.exited` cites its matching entry in `opening`. Exits run from inside out, then entries from outside in, then the leaf beginning. Reactions see the whole publication. Overlapping sets such as `manual` only select stages.

Use `restart="leg"` on a destination inside the leg to start a fresh visit even when the source also belongs to the leg. This closes and reopens the leg and any affected children while keeping its parents. A scope containing the initial cursor receives no synthetic entry. Its first exit has `opening=0` unless a real entry has occurred.

```lua
local loan = S.Time.duration("Loan", {clock=clock, scope="leg", edge="exited"})
local visit = session:query(actor, "Route.visit.leg", {})
local branch = session:query(actor, "Route.choose.dispatch", {})
local picked = S.Time.choice(session, actor, "Route", boundary)
```

Both duration and schedule accept a scope with `edge="entered"` or `edge="exited"`. The visit query returns the opening event or zero when inactive or unpublished. `S.Match.inspect` includes active visits in `visits`. Get generated fact and query names from `session:record("Route.scopes","leg")`.

Use `automatic={to="inspect"}` for a single edge or give a continuation ordered `branches` with one final unconditional fallback. Each destination must accept the source. Declare any fields used by predicates, such as the integer `visits` above. The preview returns the first matching branch number starting at one, or zero outside the source stage. Look up its destination in `session:record("Route","dispatch").destinations`. The preview does not grant release permission.

Execution records the choice once, runs shared `before` steps, runs branch-specific `before` steps and enters the destination. A pending answer can suspend those steps. Another transition on the same clock is rejected while those steps or entry are in progress. Allowed edits to other state cannot redirect the chosen branch. Pass the source stage's beginning event as `boundary` to read the recorded `event`, `boundary`, `from`, `branch` and `to`. A missing decision returns `nil`. Named procedures remain available for custom work and do not automatically record a branch.

[Scope crossing and restart tests](../tests/features/match/clock/clock_visits.lua)

### Deferred destinations

```lua
{name="dispatch", released={branches={
    {label="fragile", when=a.get(desk,"fragile"), to="inspect",
        cause=a.history("Marked"), defer={at="report",to="pack"}},
    {label="routine", to="pack"},
}}}
```

This decision sends a fragile parcel to inspection and saves a return to packing from the report. Make `report` a gate with `released={resume=true}`. The graph must allow dispatch to inspection and report to packing. The compiler checks the named edges and requires a resume branch at every declared return stage. The game must ensure its rules can reach that stage.

Use `S.Time.preview(session,actor,"Route")` to read the current branch without executing it. The result contains the source `boundary`, `from`, branch number, actual `to` and any authored `label` or nonzero event `cause`. A planned insertion includes `defer.at` and `defer.to`. The preview is absent during a transition, on a stage without a table continuation or when no branch is available. This is a trusted query. Check authority, holds and release legality through the command before displaying player options.

A branch marked `resume=true` matches only at the stage named by the innermost pending return. It may have an additional condition. A final resume branch with no pending return rejects execution. Use a following fallback when the same stage also appears in the ordinary loop. Each destination still runs the clock's normal entry checks, visit publications and actions. A direct branch taking another path leaves the return pending.

The current return is available as `S.Match.inspect(session,actor,"Run").deferred` and through the generated `Route.returnFrame` query on clocks with deferred edges. The frame identifies its source boundary, parent frame, return stage and destination. A committed `S.Time.choice` includes the new `deferred` receipt or the exact `resumed` handle. The selected branch claims or creates the return before its `before` steps run. A pause preserves that decision and a rejected transaction restores it. The `Route.chosen` fact includes trailing `cause` and `frame` event arguments.

The trusted procedure `Route.abandon` clears all outstanding returns for this clock and emits `Route.abandoned` with the old head. Match completion does this automatically. Hold and release authority still belong to the game. The [nested route](../tests/features/match/clock/clock_routes.lua) and [extra turn](../tests/features/match/clock/extra_turn.lua) tests cover both termination and deliberate cancellation.

## Priority and nested response windows

```lua
local P = require("lua.standard").Priority
local windows = P.windows("Window", { scope = a.ref(4) })
local cycle = P.define("Round", {
    scope = a.ref(4), first = 1, participants = players, windows = windows,
    drained = { a.emit("Drained") },
})
```

Compose both `windows.library` and `cycle`. Call `Round.respond` after queuing work and `Round.refresh` when changing the eligible roster. Refresh resets passes and replaces an absent holder. Inspect `s:record("Priority","Round")` for the policy and operation names.

Use `Round.order` to inspect the eligible participants and `Round.nextWork` to inspect the selected entry within the current frame. An optional `responders(work)` narrows the ordered participant list. Supply at least one eligible participant. Gate requests with `Round.canDeclare`. Setting `accumulate=false` closes declarations while work is pending in the frame. Participants can still use `Round.canPass` and `Round.pass`.

Use `window` to say when passing is allowed and `passBoundary` to say how long passes count toward the same agreement. For example, a vote allowed during any stage of a leg can use these fields in `P.define`.

```lua
window = clock.within("leg"),
passBoundary = a.invoke(clock.scopes.leg.visit),
```

Moving from departure to inspection preserves that agreement. Restarting the leg requires new passes. To require fresh passes on each stage instead, use `passBoundary=a.invoke("Route.boundary")`. The expression must return an event. Zero closes passing when a boundary is required. A reaction to the final pass can change the boundary and prevent completion. Each `PassRecorded` fact includes the event in `boundary`, or zero for an unscoped cycle. Roster, response frame and work checks still apply. See [priority across visits](../tests/features/match/priority/priority_visits.lua).

By default an agreement resolves the newest entry. Set `resolution={mode="all", order="oldest", limit=64}` to drain up to 64 entries in arrival order. Exceeding the bound rolls back the input. For ranked selection supply `tiers` and a `tie` of `"oldest"` or `"newest"` in place of `order`. The game can supply `cancelWhen` to cancel selected work.

Set `resolution.started="ResolutionStarted"` to publish a fact with `work:event controller:ref` just before the selected entry begins. A cancellation before resolution produces no start. Use `session:work_state(work)` to distinguish a suspended choice from completed work.

When work remains, `resolution.controllerAt` sets the moment used to read the next entry’s controller. The default `"settlement"` uses its current controller after the resolving program finishes. Choose `"removal"` to preserve the response owed when the last removal exposed the next entry. New work introduced later, or a retired previous controller, uses the current controller. A fresh response or refresh takes precedence in either policy.

If a cancellation or withdrawal empties the queue during resolution, removal policy uses the controller of the last removed entry for `afterDrain`. The authorizing program can belong to someone else.

For oldest or newest first resolution, set `controllerAt="removal", publishOnRemoval=true` in `resolution` to expose the successor as the agreed item leaves. A suspended resolution shows the new holder while `canPass` and `canDeclare` remain false. If responders vary by work, supply an explicit `afterResolution` successor. Settlement still reconciles later removals and responses. Ranked resolution publishes at settlement.

Trusted rules can use `a.work_controller(work,through)` and `a.work_handoff(work,through)` after an entry leaves the queue. Omit `through` for the latest state. Check that a historical identity still exists before recovering it as a live reference. The [controller history example](../tests/features/queue/control/work_control.lua) covers a buried entry, copies, rollback, restore and retirement.

Each pass records the queue revision, frame, roster, holder, successor, consecutive count and top occurrence. Editing even a buried entry invalidates earlier passes. A new response, a changed roster, another queue edit or a new frame interrupts a drain. Closing a child frame preserves its parent's pending work. [Policy tests](../tests/features/match/priority/priority_policy.lua) · [Three-player example](../tests/features/match/priority/priority.lua) · Quali policy

## Registering reactions

When several rules listen for the same event, declare the timing profiles and the facts that qualify. `S.Timing.scheduler(name, spec)` uses one channel per timing and calls `spec.listen(event, timing, dispatch)` once per pair. Return the listeners for that signal. Use `dispatch.family` and `dispatch.eligible(key, fields)` with fields named by the `eligible` signature. The separate `params` signature describes what the listener captures for later use.

Call `scheduler:bind(timing, event, key, procedure, condition, admit)` for each reaction. The admission builder receives the generated eligibility query so it can check the same condition after earlier effects. Compose `scheduler:finish(book)` with the book. Its scope, settlement boundary and active condition govern delivery through the ordinary event scheduler. A timing profile can supply `continuation` steps once for every queued admission or after an immediate resolution. A work-specific `queued` or `resolved` sequence overrides that default.

## Declarations

A player can have permission to act, pay a cost, then lose the source before the effect starts. Treat admission and execution as separate decisions. A client can show the player why an action is available now. Strata checks again when the command arrives and when its work resolves.

Start with a [targeted command](targets.md#a-complete-targeted-command) when the rule is to check the inputs, pay and apply an effect. Use `S.Declaration.define` when the game needs its own steps between payment and admission. It includes the chosen timing profile and the declaration queries. Several declarations can use the same profile. A game that calls the lower-level `Declaration.commit` directly must include `Declaration.library()` in its book. The [dispatch example](../tests/features/timing/execution/declaration.lua) uses the same Spend operation for a payment and an effect. Only the payment creates a debit receipt.

```lua
local dispatch = S.Declaration.define("Dispatch", {
    params = "amount:int", profiles = profiles, timing = "Order",
    source = source, origin = player, payment = plan,
    requires = {{"recipient", a.lt(0, a.count(recipients()))}},
    viable = function(c) return a.exists(c.source) end,
    work = {
        controller = player, proc = "Deliver", args = {a.empty()},
        slots = {{name = "recipient", items = recipients}},
        queued = {a.invoke("Round.respond")},
    },
})
```

The trusted host can use `Dispatch.allowed` and `Dispatch.play`. Both check the declared requirements, timing and payment plan in order. Include any required prepayment pool checks in `requires`. A later change can invalidate a previously viable offer. A rejected command leaves no commitment.

Use a `Payment.All` plan or a named `Payment.Any` fragment. Compose the named fragment once alongside the declaration, using matching parameter names. The [two-prompt test](../tests/features/payment/consent/declaration_methods.lua) chooses a payment method, incurs a nested fee, then selects a destination. The outer declaration retains its own receipt.

The coordinator freezes the actor, source and origin identities before charging. It applies optional `represent` steps, publishes `Declaration.committed`, runs `settle`, and tests `viable` once. Only a viable declaration runs `prepare` and enters timing admission. The push precedes the first targeting prompt. A rulebook with multiple input routes can share one trusted `Declaration.commit` implementation through `Declaration.route`. These split routes must supply their own complete preflight checks.

For a trusted explanation, call `S.Declaration.outcome(session, actor, work)`. The top-level `packet` identifies the undertaking that scheduled this work. The top-level status belongs to the work. The nested `declaration.status` describes admission, so a declaration can be admitted and its work later invalidated. The result also includes controller changes, the first reported issue if any, and the earning receipt for a reaction. A copy keeps its own work identity. This information belongs to the host. Choose which facts a player may see before publishing a view.

Read `S.Declaration.inspect(session, actor, "work", work)` or look up the same commitment by `"payment"` or `"request"`. Queries use the indexed links `Declaration.by.work`, `Declaration.by.payment` and `Declaration.by.request`. Zero is an absent link. Inspection follows these same queries, including amendments and refusals. The report includes the commitment’s `packet` and omits absent payment and work identities. Use `declaration.request` for request lookup. A command can execute multiple requests, so its invocation handle cannot identify an individual request. Only the exact push links work to its commitment. Other members of the packet and copies cannot claim a payment by proximity.

A linked payment plan carries its declaration into the generated action and its admission queries. Terms with different owners cannot share a plan. For queued work, `work.args` accepts an argument list or a builder receiving the declaration context. The [compound example](../tests/features/payment/costs/contract_compound.lua) uses `context.payment` to find the one settled debit and pass its amount to both the original and copied work. The modifier and charge run once.

[Discard in two roles](../tests/features/payment/costs/contract_discard_roles.lua) uses one operation to pay for a declaration and again during resolution. The checked cost groups the debit with its payment line. Read each return value from its own completion. Only the line’s `debit` identifies the result that satisfied the obligation.

| Status | Meaning |
| --- | --- |
| `committed` | The payment boundary has passed. No work has been pushed yet. |
| `targeting` | Work exists and admission has no final outcome yet. |
| `stopped` | Continuation failed before a push. |
| `cancelled` | Admission cancelled live work after an unavailable selection. |
| `withdrawn` | The work disappeared during admission. |
| `admitted` | Target commitment succeeded. Later work disposition is independent. |

Use `admitted`, `cancelled`, `withdrawn` and `stopped` callbacks to supply outcome steps. Each receives the frozen context and work expression when present. Runtime listeners can observe `Declaration.committed`, `Declaration.pushed` and `Declaration.finished`. For ordinary resolution outcomes use the work history.

## Payment and commitment

When an ability has several fixed prices, link them through `Declaration.linkCosts(scope, ability, costTypes)`. It returns the ordinary costs or a list of methods. Pass these to `Declaration.install` with a plan builder for each price. A method has a unique `id` and its own `costs`. The plans must forward the same work signature. Use a named payment choice if the payment itself needs a conversation.

For a price that changes with the board, `Payment.pricing` accepts `layers` keyed by cost name. Each modifier layer receives the origin, base and category. `pricing:quotes{members=members, context=context}` uses those layers for display and trusted inspection. The context function receives the session, actor, current declaration and option and returns the origin and category. `quotes.inspect(session, actor, option, true, target)` includes the contributors. `quotes.projection(session, actor)` returns a function that supplies public amounts and their source for a viewer. Submit the option through its declaration to recheck the actual price.

### Quantities, resources and allowances

Choose a quantity for a count that can change, a resource for a quantity that can also pay costs, or an allowance for a right that renews. Each declaration produces a fragment for `S.compose`. It grants no player authority. The [courier](../tests/features/payment/accounts/quantities.lua) spends fuel and a shift permit together.

```lua
local tank = S.Resource.define("Fuel", {initial=5, minimum=1, maximum=8, visibility="self"})
local permits = S.Allowance.define("Permit", {limit=2, beat=clock.beat("shift")})
local Fuel = S.Payment.Cost("Fuel", {resource=tank})
local Permit = S.Payment.Cost("Permit", {resource=permits})
local offers = S.Payment.offers{fuel=Fuel, permit=Permit}
local effects = {
    a.let("paid", offers.MayPay("dispatch", courier, payer, {Fuel(2), Permit(1)})),
    a.when(a.var("paid"), {a.invoke("Dispatch",courier)}),
}
```

Here `courier` supplies both costs and `payer` answers. Compose the clock, tank, permits, `S.Payment.library{Fuel,Permit}` and `offers.library(effects,entities)` with the game. Use `supplier(context)` on a cost to choose a different account. For a plan built directly from terms use `S.Payment.Resource{resource=tank, subject=courier, amount=2}` and register the spending operation once. Several costs can share the same resource and receipt operation.

`S.Quantity.define("Cargo", {maximum=8})` provides the same count operations as the tank. Bounds are nonnegative integers. The minimum defaults to zero and the initial value defaults to the minimum. With no ceiling, native integer overflow fails the operation. Pass a field name to choose storage or an existing integer Field declaration to reuse its initial value and visibility. Keep authored entity values inside the bounds and direct subsequent changes through the declaration.

| Expression | Result |
| --- | --- |
| `tank.value(unit)`, `tank.project(unit,delta)` | Read the stored value or preview a signed adjustment against both bounds. Neither runs intervention. |
| `tank.change(unit,delta)` | Apply the adjustment and return the signed amount applied. `Fuel.changed` reports subject, prior value, original request, effective request, final value and signed change, including zero. |
| `tank.write(unit,delta)` | Build a write for a simultaneous batch. The enclosing action owns intervention and publication. |
| `tank.available(unit)`, `tank.spend(unit,n)` | Read capacity above the floor or require an exact positive debit through the ordinary change procedure. A partially applied loss fails payment. |
| `permits.used(unit)`, `permits.available(unit)`, `permits.exhausted(unit)` | Read current usage, remaining capacity or whether the limit was reached. Outside a visit both counts are zero. |
| `permits.spend(unit,n)`, `permits.use(unit,n,steps)` | Charge immediately or check first and charge after the steps in the same visit. The latter holds no reservation. `Permit.consumed` identifies the subject, charge, total used and opening. |

Give an allowance exactly one renewal rule. A clock `beat` follows a stage or enclosing scope. A `boundary` takes an event expression or a function of the subject, such as `dock.current`. Zero means inactive. A new opening renews even when the label repeats. For either form, project usage through the query because old storage can survive the visit. With `manual=true`, each `renew(unit)` opens a fresh interval and resets the counter, which can have its own `visibility`. The first renewal enables use.

Private payment offers bind scoped charges to the supplier and opening. Expired consent cannot spend the new allowance. A direct choice rechecks the chosen method, so a different valid method can still succeed. Use [Once](#reserving-a-once-per-boundary-response) to hold a single opportunity pending a decision, or [allocation holds](../tests/features/payment/accounts/obligation_accounts.lua) to reserve a quantity across obligations. See the [workshop and ferry tests](../tests/features/payment/accounts/allowances.lua).

The Quali HP resource supplies its existing Field, subject and procedure names, sets `publish=false` and supplies `paid(target,n)` for linked HP facts. Damage, Life Loss, Heal and Life Gain retain their own rules. Step and Turn use visible counters with explicit renewal. Quali disables generic consumption facts so that movement correction retains its existing evidence contract.

### Named costs

A cost specifies what will satisfy an obligation. A payment chooses and commits a method. The same cost declaration builds terms for a rulebook action or an offer made during resolution.

```lua
local S=require("lua.standard")
local a=require("lua.author")
local objects=S.Definitions()
local coins=objects:field("coins","int",0)
local ticket=objects:field("ticket","bool",false)
local Cost=S.Payment.Cost
local Coins=Cost("Coins",{balance=coins})
local Surrender=Cost("Surrender",{
    candidates=function() return a.lookup(ticket,true) end,
    debit=function(_,item) return {a.invoke("ReturnTicket",item)} end,
    fulfilled=function(_,item) return a.negate(a.get(item,ticket)) end,
})
local offer=S.Payment.offers{coins=Coins,surrender=Surrender}
local fare=offer.Methods{
    {id="cash",costs={Coins(2)}},
    {id="pass",costs={Surrender()}},
}
local effects={
    a.let("decision",offer.Payment("fare",a.controller(),a.controller(),fare,true)),
    a.when(offer.Paid(a.var("decision")),{a.invoke("Board",a.controller())}),
}
```

Install `objects:library()`, `S.Payment.library({Coins,Surrender})` and `offer.library(effects,entities)` once with the game's operations and abilities. The offer compiler allocates method identities in the setup entity list. Use `offer.Pay(name,source,payer,costs)` for a required step or `offer.MayPay(...)` for a boolean expression. `offer.Paid(decision,"cash")` reads the particular decision. The [runnable ferry example](../tests/support/named_costs.lua) exercises refusal, a failed return, a different choice after restore and the committed receipt.

Choose one instrument per cost. A balance field supplies guarded subtraction. A balance query needs a designated debit. A candidate list supplies a distinct selection for each unit owed. A readiness predicate admits one operation. The default supplier is the source. Override `supplier(context)` to charge another account. A custom `debit` supplies steps and can add a `fulfilled` predicate checked after the operation in the same transaction. For an existing trusted procedure use `operation` with an Operation symbol and have that procedure enforce its own fulfillment. Give `offers.library` a third argument to apply game-specific authority and price rules when constructing each option.

In a symbol catalog, each cost belongs to its declaration or named payment offer. Inspect `line.application` and `adjustment.application` on the trusted receipt. A cash fare above points to `methods.cash.costs.1`. A charge without alternatives uses `costs.1`. Follow `S.Symbols.describe(session, application.owner).applications[application.site]` for the printed amount or the quantity field dependency. Multiple charges can share one operation. An added surcharge has no printed application. Unlinked plans and missing publisher history provide no such evidence.

### Explicit payment plans

Use `Payment.library` once with the operation names supplied by the game. Compose `Payment.All` with the rulebook action builder to use the same terms for the native affordability query and the debit. This example assumes a trusted `Spend(account:ref, amount:int)` procedure.

```lua
local Payment = require("lua.standard").Payment
local R = require("lua.standard.rulebook")
local account = a.arg("account")
local plan = Payment.All {
    payer = a.actor(), source = account,
    authority = {{ "owner", a.eq(account, a.actor()), reason = "wrong account" }},
    terms = {
        Payment.Resource {
            subject = account, operation = "Spend",
            balance = a.get(account, "credits"), amount = a.arg("amount"),
        },
    },
}
plan.params = "account:ref amount:int"
plan.public = false
local purchase = R.action("Buy", plan)
local receipts = Payment.library({ "Spend" })
```

Compose `purchase` and `receipts` with the book. Query `Buy.allowed` before committing. `Payment.Resource` accepts a variable amount, an optional pure `adjust(base)` expression builder and a minimum of one by default. With `minimum = 0`, a waiver records the adjustment and skips the debit. [Shared balances](../tests/features/payment/selection/payment_capacity.lua) reserve the sum of adjusted charges across operations. Use an integer field or single-account integer query as `balance` to read it for the supplier or an explicit `account`. A direct read also carries the account it reads. A resource or allocation declares which stored field backs its availability query. Charges against that field on the same account share the tightest quoted limit, including when they use different operations. Other single-account symbolic queries identify their own pools.

A computed formula has no implicit storage owner. Supply `pool = credits` for a declared field or `pool = tank.available` for its query to share capacity with direct reads. Use a common string for an independent named pool. Set `account` explicitly when the supplier spends another account’s balance. Without a pool, a computed formula groups by operation and account. Each contributing operation retains its own receipt. `Payment.Operation` checks readiness before calling a one-subject operation.

For an exact receipt, supply a `committed(receipt)` builder to `Payment.All` or `Payment.Any`. It returns steps compiled into the chosen plan immediately after the commitment fact. For example, `committed=function(receipt) return {a.emit("Purchased",receipt)} end` links the purchase to the precise bill even if the same supplier spends again. Queries and unsuccessful commitments run no completion steps. [Alternative methods](../tests/features/payment/costs/payment.lua) · Quali declaration

### Payment during resolution

Use `Payment.Resolution` when the payer decides while an ability is already resolving. The [port example](../tests/features/payment/consent/resolution_payment.lua) charges a pilot while a dispatcher resolves a voyage.

```lua
local pilot, vessel = a.arg("pilot"), a.arg("vessel")
local plan = Payment.All{
    payer=pilot, source=vessel,
    authority={{"pilot", a.eq(a.get(vessel,"pilot"),pilot)}},
    terms={Payment.Resource{operation="Spend",subject=pilot,
        balance=a.get(pilot,"credits"),amount=2}},
}
local lock = Payment.Resolution("Lock",{
    params="pilot:ref vessel:ref", plan=plan, optional=true,
})
```

Compose `lock` with the game and its payment library. Use `lock.allowed(pilot,vessel)` for the live decision. The rulebook compiler can also produce a standalone predicate through `R.assessment(name,params,checks)` for ordinary checks without spending permissions. Within an ability bind `a.let("paid",lock.invoke(pilot,vessel))` once. Reusing the local reads the result. Invoking the operation twice requests two payments.

An optional payment asks the payer to accept or decline, even if only decline is available. The offer describes the options at the time of asking. Acceptance checks the original payer and source against live terms. If eligibility changed, the answer is rejected and the original offer stays open. Omit `optional` to require payment. Unaffordable mandatory payment ends the effect through the ordinary unavailable path. A named `Payment.Any` plan can still ask for a method after acceptance. Compose that plan alongside the resolution definition.

A resolution inherits the inputs of its `Payment.Any` plan. A wrapper may supply extra arguments or reorder the named inputs while retaining their types. With an explicit `choice`, optional consent covers the option shown when asking. If an interrupt changes that option, acceptance fails even if both options are affordable. The payer can still decline. [Consent test](../tests/features/payment/consent/payment_consent.lua)

`Payment.inspectResolution(s,actor,work,ordinal)` returns the latest decision by default. It identifies the exact step, payer, source, status and any committed receipt. The status is `paid`, `declined` or `unavailable`. An unanswered question has no decision. A rejected answer creates none. Read the receipt with `Payment.inspect` on the trusted host.

With `Payment.Any` and method references, set `direct=true` on the resolution definition to choose a method or decline in one question. Each option accepts a term list or `{terms=...,authority=...}` for additional eligibility checks. Required choices prevent interruption and answer a singleton automatically. Optional choices recheck the selected method on submission. A receipt from a named method exposes its stable `method` identity. Use `result="decision"` to return a `Payment.decision` event to the caller for later branches.

Gather any choices before spending. Consumption and debits run in an [atomic scope](api.md) so a late failure or suspension cannot expose a partial payment. A reaction to `Payment.committed` can ask for input after the entire bill exists.

### Charges added to a bill

Use `Payment.pricing` when a modifier can introduce a cost that has no printed line. The [transport example](../tests/support/pricing.lua) uses two declared costs, Fuel and Fee. Even if a ticket lists Fee first, the payment spends Fuel first.

```lua
local tariff = S.Payment.pricing("Transit", {
    costs={Fuel, Fee},
    adjust=rate,
    active=function(cost)
        return cost == Fee and a.lt(0, a.get(station,"fee")) or false
    end,
    eligible=function(_, ctx) return a.eq(ctx.payer, a.ref(1)) end,
})
local ride = tariff:plan({}, {category=1})
```

Compose `tariff:library()` once. Supply `ride` as the payment of a declaration or use its `requires` and `apply` together. A plan takes at most one printed term per declared cost. `adjust(cost, ctx)` returns the function that quotes a base amount. A modifier declaration's `quote` supplies the adjusted amount, contributors and finite uses. Its `inspect(session, actor, args, explain)` reads the same amount and looks up contributors and claims only when requested.

An integer `category` enables additions when the tariff provides an `active(cost)` predicate. The game chooses whether the category represents a service class, ability family or another distinction. Omit it to price only printed terms. The payer defaults to the actor, the origin to the payer and the source to the origin.

`authority(costs, ctx)` supplies the checks on printed charges. For an absent term Strata starts at zero, tests activity, checks `eligible(cost, ctx)` for a positive added charge and checks the same instrument used for payment. An inactive addition cannot spend a use. An empty ticket with no active surcharge opens no payment. Use `tariff:option(costs, ctx)` for the terms and authority of a payment method.

### Adjustable action costs

`Payment.Operation` and `Payment.Selection` accept `amount` and the same `adjust(base)` quote as a resource. The default count is one. An operation allows zero or one after adjustment. A waived operation skips the readiness requirement and debit.

```lua
Payment.Selection{
    operation="Return", subject=buyer, candidates=ownedItems,
    amount=2, adjust=discount.quote,
}
```

For a declaration that needs the first selected object later, add `bind="part"`. [Named payment results](targets.md#named-payment-results) handle the prompt, waiver and receipt inspection. Eligibility checks run before exposing choices. A refusal can name `part` as its parameter without replacing the check for the selected object.

A selection reserves distinct objects, one receipt line per object. The lower-level `selected` expression occupies the first slot and accepts a `waived` predicate to validate a custom representation of a zero cost. Remaining choices are exclusive and precede all spending. The [counted reservation test](../tests/features/payment/selection/payment_counts.lua) checks overlapping pools, an impossible demand, a forced answer, restoration and replay. `a.selection_options(reserved,pools,true)` checks feasibility. Omit the final flag to ask which objects can fill the first outstanding slot. Each pool has an `items` list and a `count` expression.

### Deferred Watch responses

[WatchSnapshot](../lua/standard/watch/snapshot.lua) gives a proposal a stable list of matching bindings. Supply a Watch kind, a subject expression, an optional second subject and an optional predicate. The two subject indexes merge in registration order and remove duplicates.

```lua
local offers = S.WatchSnapshot("Offers", {
    kind=11, params="buyer:ref vendor:ref",
    subject=a.arg("buyer"), other=a.arg("vendor"),
    where=function(item) return a.lt(0,a.get(item,"strength")) end,
})
```

Compose this with `S.Bindings.library`. Use `Offers.matches` for projection. `Offers.capture` returns the opening event when nothing matches. Otherwise it publishes a snapshot. Call `Offers.commit(snapshot)` once on acceptance to spend finite uses. The rulebook decides when to commit and whether to discard an unaccepted proposal. A copy can retain the same snapshot without committing again. Read the original bindings through `offers.items(snapshot)` and their historical fields through `a.at(snapshot,a.id(item),field)`. The [standalone test](../tests/features/intervention/bindings/watch_snapshot.lua) covers rollback, duplicate commitment, a later registration and replay.

### Continuous adjustments and attribution

A [modifier definition](../tests/features/intervention/bindings/modifier_evidence.lua) generates a value query and a separate contributor query from the same ordered layers. A layer can select indexed grants with `kind` or supply a live list expression through `bindings(target)`. An optional `where(item,current)` tests the running value. A custom `value(item,current)` replaces the default strength field.

A layer with [`distinctBy="vendor"`](../tests/features/intervention/bindings/distinct_modifiers.lua) selects the first candidate for each vendor before testing `where`. Filter out ineligible offers in `bindings` if another offer from that vendor should take over. Grouping starts over on each layer. A grouped candidate still has its own identity and can appear in the contributor query. Native `a.unique_by(items,field)` performs the same selection on any supplied list of live references.

```lua
local price = S.Modifiers.define("Price", {
    params="buyer:ref n:int", target=a.arg("buyer"), base=a.arg("n"),
    layers={{kind=1, operation="add"}, {kind=2, operation="min"}},
})
local charge = S.Payment.Resource {
    subject=buyer, amount=n, operation="Spend", balance=a.get(buyer,"credits"),
    adjust=function(base) return price.quote(buyer,base) end,
}
```

Compose `price` with the game. `Price(buyer,n)` computes the amount. `Price.contributors(buyer,n)` returns distinct identities in order of first change, omitting suppressed and ineffective entries. It uses the native scan collector to gather each layer's contributors without copying a growing list for every candidate. The contributor query evaluates the layers separately. It runs on request or when freezing attributed payment terms. Ordinary affordability checks only request the amount.

By default `price.quote` gives `adjust` the amount and its contributors. Existing single-expression adjustments still work. Each `Payment.inspect` adjustment includes a detached `contributors` list, frozen before `Payment.opened`. Contributions that cancel out still appear in the receipt. For an integer modifier quote, `adjustments[i].changes` preserves each effective numeric step in application order. A step includes `event`, `binding`, the one-based `layer` and the running values `before` and `after`. One binding can occur twice here while appearing once in `contributors`. For example, a fee and a cap on the same license can take a quantity from 4 to 7 and back to 4. See [suspended payment with two layers](../tests/features/payment/costs/payment_layers.lua).

Rulebook programs can query `Payment.changeCount(adjustment)` and `Payment.changeAt(adjustment,ordinal)` using the adjustment event. Ordinal 1 retrieves the newest change. Each `Payment.change` fact links back to that adjustment. A custom adjustment that supplies only a final price leaves the list empty. The contributor pass captures the numeric steps before choices, grant consumption and opening listeners. Publication takes place with the adjustment inside the payment transaction. An aborted payment retains no change facts.

A modifier layer may supply `claim(binding,initial,before,after)` to specify when a finite binding spends one use. The initial value is the price entering this layer. The other two values surround the individual edit. `where` must also match. A layer can therefore spend all discounts that saw a positive initial cost even if the first discount covered it. The generated `Price.claims` query and third return from `price.quote` name those bindings. Queries and rejected payments spend nothing.

Pass the entire quote through `Payment.Resource.adjust`. `Payment.All` freezes the uses alongside the contributors, finishes payment choices, then consumes each distinct binding once before publishing `Payment.opened`. This prevents a nested purchase from taking the outer payment’s use. The receipt’s `adjustments[i].uses` retains the identities for that term even after retirement. With `skipEmpty=true`, a plan with no debit, contributor or spent use produces no payment receipt. [Nested two-instrument payment](../tests/features/payment/costs/payment_claims.lua)

### Alternative instruments

[Payment.Any](../tests/features/payment/costs/payment.lua) compiles one plan per alternative. Supply a one-based integer `choice` for direct selection, or [distinct method references](../tests/features/payment/selection/payment_choices.lua) for automatic discovery. For example, assume `Spend` consumes credits, `Return` accepts a payer and an item, and entities 5 and 6 identify methods.

```lua
local checkout = Payment.Any("Checkout", {
    payer = one, source = one, methods = {a.ref(5), a.ref(6)},
    authority = {{"owner", a.eq(one, a.actor())}},
    options = {
        {Payment.Resource{operation="Spend", subject=one, balance=balance, amount=3}},
        {
            Payment.Selection{operation="Return", subject=one, candidates=first},
            Payment.Selection{operation="Return", subject=one, candidates=second},
        },
    },
})
```

`Checkout.options` returns only affordable methods. `Checkout.allowed` tests whether any method remains. Calling `Checkout` asks the payer to choose when needed. A selection may supply a fixed `selected` reference. Remaining slots reserve distinct subjects before spending. The native [matching query](../tests/features/selection/distinct_options.lua) removes choices that would leave a later slot impossible. One viable option is automatic. Multiple options suspend with a protected question. Failed inputs roll back. Later game outcomes such as a Fizzle can leave a completed payment intact.

### Receipts and reversal

```lua
local receipt = s:query(actor, "Payment.by.source", {sourceId, 1})
local bill = Payment.inspect(s, actor, receipt)
```

Use `Payment.by.payer` for payer history. Ordinal 1 is newest. Zero means no matching receipt. The trusted host gets a detached record with stable payer, source and cause, ordered `adjustments` and `lines`, and completion and reversal events. It may contain private selections. Publish only the fields authorized for the viewer.

An instrument with `returnsDebit=true` returns an event handle from its operation. The line retains that exact handle as `debit`. [Payment.reversal](../tests/features/payment/settlement/payment_reversal.lua) takes an `authorize(payer,source,receipt)` predicate and per-operation `eligible(line)` and `compensate(line)` builders. It rejects missing handlers, empty or incomplete payments and repeat reversals. It checks the whole receipt before reserving it and compensates in reverse order. Compensation is synchronous and atomic. An attempted suspension fails. The game decides what restitution is legal.

Quali payment policy selects ownership, Energy reduction and debit order. Lethal payment test follows a receipt across departure.

## Deferred reactions and resource attribution

[Reactions.on](../lua/standard/timing/reactions/dispatch.lua) builds one listener for an authored fact. Supply its subject, membership query, controller, route family, key and argument expressions. The engine filters the selected members against the family. Stable order uses the supplied list order. Controller order asks which to enqueue next, with the last choice at the top of the stack. The game chooses whether pending work is linked to source lifetime. The [dispatch test](../tests/features/timing/reactions/dispatch.lua) saves mid-choice, changes ownership and retires a binding after earning.

For [owner ordering](../tests/features/timing/reactions/owner_order.lua), choose `T.OwnerOrder` on an Event profile or `order="owner"` on a direct listener. Supply one `subject`, its combined `members(subject)`, an ordered participant list `owners`, and selectors `owner(member,source)` and `controller(subject,member,source)`. Each owner orders its eligible bindings privately. A singleton skips the prompt. A missing owner rejects the input. Strata freezes source, controller and owner before the first choice. After all choices the channel receives `arguments(member,source,controller,cause,owner)`. Other fields read by that builder remain live. [Priority tests](../tests/features/match/priority/priority_policy.lua) also cover a child window that hands off priority and finishes before the parent returns.

### Credits and deferred costs

```lua
local S = require("lua.standard")
local units = S.Allocation("Units", 4, {order="oldest"})
local cost = S.Payment.Obligation("Cost", {
    default=4, allocation=units,
    accept=function(who,receipt) return a.get(who,"present") end,
})
local immediate = S.Payment.Resource {
    subject=payer, amount=3, allocation=units,
}
```

Compose `units` and `cost` once with the rulebook. Here entity 4 is a neutral default. Use `immediate` in a payment plan with `Units.debit` registered in `Payment.library`. Several obligations can share the same allocation. The game supplies the eligibility predicate and grants access through its own authorized operations.

| Trusted call | Contract |
| --- | --- |
| `Units.credit(account,amount,source)` | Records a positive lot with its earning event. Use the opening boundary for unearned units. |
| `Units.balance(account)`, `Units.reserved(account)`, `Units.available(account)` | Read total, held and free units directly. Immediate payments check the free amount. |
| `Units.debit(account,amount)` | Spends free units, oldest first by default or newest first with `order="newest"`. Returns the debit event. Publishes a group of `Units.spent(receipt,account,amount,source,obligation)` facts. |
| `Units.reverse(debit)` | Restores an independent debit's original lots once. An obligation controls its own compensation. Spent lots remain stored to support exact restoration. |
| `Cost.open(payer,amount,paid)` | Requires funds for the total. Reserves the unpaid portion before debiting the initial amount. Returns the commitment handle. |
| `Cost.transfer(receipt,to)` | Moves the remaining hold to an eligible party with sufficient free funds. Initial charges stay with their original payer. |
| `Cost.adjust(receipt,amount)` | Sets the outstanding amount. An optional `adjust(who,receipt,previous,amount)` predicate can restrict changes. |
| `Cost.active(receipt)`, `Cost.balance(receipt)`, `Cost.payable(receipt)` | Distinguish an inactive receipt, an outstanding amount and whether settlement would charge or release it. |
| `Cost.settle(receipt)` | Closes the live entry before listeners run. Charges the remaining amount if eligible and returns true. Otherwise releases the hold, restores the original debit and returns false. An inactive commitment rejects settlement. |

Open, transfer, adjust and direct debit each have a matching `.allowed` query. `S.Payment.inspectObligation(s,actor,"Cost",receipt)` returns the original terms, chronological edits, status and exact initial and final debit handles. The account receiving compensation must still exist. A game with different restitution rules can supply custom `debit` and `compensate` builders instead of an allocation. That game owns its capacity policy. The debit builder's optional second result is the event supplied as the fourth compensation argument. [Shared account and rollback tests](../tests/features/payment/accounts/obligation_accounts.lua)

### Reserving a once-per-boundary response

```lua
local support = S.Once.define("Support", {boundary=a.history("Round")})
local eligible = units.select("EligibleLine", {
    order="first",
    where=function(source) return a.invoke("Qualifies",source) end,
})
```

Compose `support` and add the `eligible` query definition. A reservation requires a nonzero opening. Use `beat=clock.beat("shift")` in place of `boundary` to follow a named interval. `EligibleLine(debit)` returns the first qualifying spending fact, or zero. Use `order="last"` for the last qualifying fact. The game can test the exact source, amount, account and fact provided to `where`. This choice is independent of the order used to consume credits.

Check `Support.available(subject)` and call `Support.reserve(subject,claim,source)` before asking the player. The result is a reservation event. Only the matching `Support.pending(subject,token)` can be consumed or cancelled. Cancellation frees the opportunity. Consumption keeps it spent until the boundary changes. Changing the boundary invalidates a pending token. A later reaction can find the consumed claim with `a.history_by("Support.consumed","claim",receipt)`.

[Example rulebook](../tests/support/commitment/scenario.lua) · [Competing responses, departure and independently targeted copies](../tests/features/payment/accounts/allocation.lua)

## Origins and lifetimes of grants

`S.Bindings.library(defaultOwner)` provides the indexed registration store. A plain `Bind` uses the same entity for attribution and cleanup. Use [`S.Bindings.assign`](../tests/features/intervention/bindings/binding_origin.lua) to name those roles independently.

```lua
local grant = S.Bindings.assign {
    kind=7, origin=a.id(sponsor), anchor=account, subject=account, scope=1,
}
```

The expression returns a fresh binding. Its `bindingOrigin` is an identity that survives retirement of the sponsor. The stored `source` is the cleanup anchor. `Bindings.release(endpoint)` withdraws grants whose anchor or subject matches. A grant that requires the sponsor to stay active would set `anchor=sponsor`. The holder controls explicit revocation and transfer.

`Bindings.expire_at(name,event,scope,where)` selects the whole scope. `Bindings.expire_source(name,event,anchor,scope,where)` restricts expiration to the named anchor and scope. Both exclude registrations made during the boundary and publish `Binding.expired` with the affected identities. Scope zero has no clock deadline. Keeping a grant active while an entity stays in play requires wiring its departure signal to cleanup.

## Vetoing a proposed action

`S.Veto` selects one active Watch after admission and before settlement. The first registered match wins across a global scope and all supplied subjects. The binding supplies its original source and registration event, even when the last use retires it.

```lua
local veto = S.Veto("Stopped", {scope=board, reason="intercepted"})
local transfer = D.proposal("Transfer", "unit:ref amount:int", {
    a.guard(a.lt(0, a.arg("amount")), "invalid amount"),
}, {
    a.set(a.arg("unit"), "fuel", a.arg("amount")),
})
local guarded = veto.protect(transfer, 11, a.list(a.arg("unit")))
```

Compose `veto`, `S.Bindings.library` and the guarded definition into the rulebook. Supply one Watch kind per protected action family. Rulebook actions also expose this boundary before spending permissions. The generated fact records the proposal, kind, targets, binding, source and registration. Only the winner spends a use.

Trusted bodies can issue `a.veto(sourceId,reason)`. A veto ends the nearest void Ability and leaves resolution cleanup to its caller. Direct void inputs can end with a [committed intervention](decisions.md#committed-interventions). Earlier steps remain committed in both cases. Place the boundary before the proposal's first write. Atomic attempts, mandatory sections and unsupported return contracts reject an unsafe unwind and roll back the input.

## Prevention

Compose `Bindings.library(defaultOwner)` once. A grant uses `Bind` and a game-defined integer capacity field. Declare the incoming quantity, recipient and grant kind together.

```lua
local ward = S.Prevention.define("Absorb", {
    params = "target:ref amount:int",
    target = a.arg("target"), amount = a.arg("amount"),
    kind = 7, remaining = "capacity",
})
```

`Absorb.preview` returns the remaining incoming quantity without spending. `Absorb` rechecks each eligible binding before spending and emits `Absorb.used(request,binding,source,before,used,after)`. The request identifies this call. The source is the binding's original grantor. Both identities remain readable after retirement. Supply `applies(binding,left)` to narrow eligibility. Set `chargeOnZero=true` to spend a limited use even when earlier grants absorbed the entire amount. Preview evaluates the present grants. Additional effects from listeners on the receipt occur only during execution. See [grant withdrawal during a hit](../tests/features/intervention/proposals/prevention_pool.lua).

Supply `workField="onlyWork"` to restrict a grant to one pending occurrence. Declare that field as an event with a zero default. Zero permits any occurrence. The execution path derives the work identity from its enclosing resolution. A host can call `.previewAt` with the usual arguments followed by a pending work handle. A copy gets a distinct handle even if it has the same arguments. Use `s:work_of(receipt)` or `a.work_of(event)` to inspect the scope after resolution. [Nested work and interruption](../tests/features/history/causes/work_scope.lua) · Original and copy comparison

### One response across several results

```lua
local cover = S.Prevention.occurrence("Cover", {
    kind=2, scope=board, params="amount:int",
    applies=function(binding)
        return a.lt(a.get(binding,"strength"),a.arg("amount"))
    end,
})
```

Compose `cover` alongside the binding library. A binding whose subject is `board` covers the whole Action. A binding on an individual subject covers only that result. Register a one-use binding for the next match or zero uses for repeated protection. Each matching response prevents the entire remaining amount. An application with zero remaining still consumes a matching use.

Use `cover.single(target)` at the beginning of a scalar Action to bind the local `responses` list. For an Action with distinct targets use `cover.group(targets,calculate)` once. The callback builds the calculation expression for a target and its captured list. Keep the scope distinct from the targets. Bindings are claimed before calculation, ordered by identity across both scopes, and retained as evidence after retirement. The calculation calls `Cover.apply(request,target,amount,matches)` with the Action opening handle and the frozen list. It returns the unprevented remainder. The typed parameters of `applies` come from the Action.

`Cover.matches(subject,amount)` previews one endpoint without spending. `Cover.used` records the request, binding, source, target, available amount, applied amount, removal flag and registration. `Cover.total(request,source)` sums the source’s contribution from that request’s indexed rows. The names are available from `s:record("Prevention","Cover")`. See the [nested request and restore test](../tests/features/intervention/proposals/occurrence_prevention.lua).

## Settlement and replacement decisions

### Conditions and observation

Describe a predicate over one subject's fields once. The settlement below installs the condition, tracks the fields read by its predicate and subscribes to changes. The game chooses the observation boundary.

```lua
local S = require("lua.standard")
local overload = S.Condition.define("Overload", {
    where = function(read) return a.lt(0, read("load")) end,
})
local cleanup = S.Settlement.define("Cleanup", {
    scope = a.ref(1), condition = overload, limit = 32,
    on = {{event=overload.changed, subject=a.arg("subject")}},
    treatments = {{
        name = "Clear",
        where = function() return true end,
        apply = function(unit) return {a.set(unit, "load", 0)} end,
    }},
})
```

Use `overload.test(unit)` for a live reference, `overload.matching(units)` for an ordered filter and `overload.at(identity, event)` for a historical test, including after retirement. Capture an identity with `a.id(unit)` while the reference is live. The reader accepts field symbols and names. Historical predicates support local fields, constants, arithmetic, comparisons, boolean operations, count and containment. Opaque calls and other subjects need an explicit rule.

After a write, `overload.observe(unit, a.anchor())` compares the current answer with the answer at the command boundary. For a shorter interval, save `a.cursor()` before the writes and pass that event instead. Only differing answers publish `Overload.changed(subject, before, after, since)`. Intermediate changes inside that interval are invisible. See [entry, exit and a two-wave score decision](../tests/features/settlement/conditions.lua).

### Settlement

The fragment supplies `cleanup.due(items)`, `cleanup.busy()`, `cleanup.settle(items)`, `cleanup.batch(plan)` and the `cleanup.settled` fact name. To share a condition across settlements, compose it once and use `consequence=S.Consequence{when=overload.test, treatments=...}`. A custom `when(unit)` function can use other queries. Settlement reads the predicate and follows calls into the query definitions installed in this book.

For example, consider a relay that depends on a provider. The game declares the eligibility rule once.

```lua
local function due(unit)
    return a.and_then(a.get(unit, connected), a.get(a.get(unit, provider), offline))
end
```

A write to `connected` or `provider` rechecks the relay itself. A write to `offline` rechecks the relays currently pointing to the changed provider. Each intermediate reference also supplies its own dependency, so relinking during treatment uses the new relationships. The [relay test](../tests/features/settlement/contract_settlement_dependencies.lua) includes a named query returning a reference and a two-hop read.

Use `session:record("Settlement", "Cleanup").reads` to inspect the possible field paths and enclosing queries. Symbolic references retain qualified identities. The flat `watch` list names the indexed fields. Use the settlement receipt to find which subjects actually received a treatment.

If the predicate uses `a.lookup(home, station)` or `a.has_value(home, station)` with the tested subject as the key, a write to a worker's `home` rechecks its previous and current stations. The [station example](../tests/features/settlement/contract_settlement_lookup.lua) uses a named query and a direct existence test. Each read retains its operation, so inspection distinguishes a station's own `home` field from workers pointing to that station. Intermediate destinations within a wave do not independently trigger a check.

A [new worker](../tests/features/settlement/contract_settlement_creation.lua) contributes its final assignment even if the field kept its default. When a [worker retires](../tests/features/settlement/contract_settlement_retirement.lua), the station at the start of the wave is reconsidered. Settlement derives both from the installed lookup or presence check. All such reads share the same two lists of arrivals and departures for that wave.

When a predicate asks `a.live(a.get(unit, provider))`, retiring that provider changes the answer even if nobody rewrites the link. Settlement follows the wave's indexed departures back through the reference fields. The [provider test](../tests/features/settlement/contract_settlement_liveness.lua) also covers nested queries, `a.exists` over an identity field and `a.exists(a.id(reference))`. A consumer disconnected before the wave stays outside this request. Guard reads of a provider's fields with a short-circuit liveness check.

Use `watch` for extra fields whose changed identities are themselves candidates. Supply `affected(since, due)` when the game must translate a change into a population, such as a shared switch, a composite lookup or a membership query keyed by another object. Other dependencies on history, queue state or arbitrary events need game-authored notification or mapping. The game still supplies the initial subjects and publication boundaries.

Compose `cleanup` with the rulebook. To subscribe to individual subjects, add `on = {{event="Changed", subject=a.arg("item")}}` to the settlement specification. An inactive rule, a retired subject or a condition that is already false skips the entire settlement call. `Cleanup.due(subjects)` projects the unique live subjects matching the condition. `Cleanup(subjects)` runs the same query, then freezes the first matching treatment for each subject before applying any. A missing treatment rejects the input. Supply either an individual `apply(unit)` or a `group(pool)` builder. Optional `publish(unit)` steps share a grouped publication after all treatments. Use stable identities for subjects that may retire.

Each wave rechecks previous subjects, nested requests, the identities changed in watched fields and optional `affected(since,due)` dependencies. The engine uses indexed journal ranges and walks reference indexes back to the subjects. `Cleanup.busy()` covers mandatory work, including suspension. Set `settlement="Cleanup"` in `Timing.events` to capture occurrences during cleanup and deliver when settlement releases them. A nonempty settlement emits `Cleanup.settled` once after the loop. Pass that event to `S.Settlement.inspect(session,"Cleanup",event)` for the start and ordered waves of treatment assignments. A receipt identifies the assigned group even when a sibling has since retired. The game's own facts describe the actual effects. See [nested waves](../tests/features/outcomes/discovery/consequences.lua) and [failure during a protected decision](../tests/features/settlement/mandatory.lua).

### Observe before treatment

Compose the settlement and its publishers first. Pass that book and `settlement=cleanup` to `T.events`, then compose the resulting scheduler with the book. When a listener and a settlement subscription share a fact, the capture rule runs just before the first subscription for that fact. Delivery waits through treatment and any protected choice. If the condition is already clear, delivery resumes at the end of the fact without requiring a settlement receipt. For a grouped publication the last sibling remains the release point.

The [sensor test](../tests/features/timing/reactions/observation.lua) exercises both a single fact and a group. Cleanup changes the operator and retires the sensor. The rulebook can admit using the frozen identity and operator, or use `T.lapse(receipt)` if the sensor must still exist. Use historical IDs for participants that may retire. If a batch deliberately publishes after treatment, the publisher must supply any earlier observation boundary or frozen inputs its listeners require.

### Simultaneous changes

Use the same settlement fragment's `batch` builder inside an Action. The game supplies the writes to perform and the disposition of the affected group. For example, the following step assumes a declared `Cleared(unit:ref)` fact and the earlier overload rule.

```lua
local unit = a.var("unit")
local incoming = a.arg("units")
local step = cleanup.batch{
    subjects = incoming,
    commit = {a.each(incoming, "unit", {a.set(unit, "load", 1)})},
    apply = function(due, pools)
        return {a.each(pools.Clear, "unit", {a.set(unit, "load", 0)})}
    end,
    publish = function(due)
        return {a.each(due, "unit", {a.emit("Cleared", unit)})}
    end,
}
```

Strata commits the writes against a shared baseline, freezes treatment assignments and runs the group policy once. The three builders `apply`, optional `publish` and optional `cleanup` receive the ordered subjects due, a table of named treatment lists, and the event just before the batch. The builders also run for an empty due list, so an Action can report changes to survivors. Only the first wave uses this policy. Subsequent waves use the ordinary treatments. A nested batch returns a `.joined` receipt under the outer delivery boundary. Inspect either receipt with `S.Settlement.inspect`. See [nested batches and rollback](../tests/features/settlement/settlement_batch.lua) and Quali group losses.

Watched changes from the initial commit count toward the second wave, even for subjects outside the first group. Exhausting the wave budget rejects the input.

[Match results](#match-results) install the terminal rule automatically. For a standalone event, `S.Settlement.terminal{name=...,event=...,cleanup=...}` returns an after rule. It finishes active void Abilities, cancels queued work, runs the supplied disposition steps and cancels work they queued.

Use `a.stabilize(limit, steps, again)` inside a trusted mutable program. Each pass runs the steps and then evaluates a boolean continuation. An expression can reference locals declared during that pass. False completes immediately. True on the final pass raises `stabilization budget exhausted`. The positive limit is evaluated once and can be at most 65,536. The independent native execution budget still applies. A failed input rolls back to its starting checkpoint, including a previously suspended decision. Exhaustion alone does not establish a cycle. See the [resumption and rollback tests](../tests/features/settlement/stabilize.lua).

[Reactions.on](../lua/standard/timing/reactions/dispatch.lua) accepts an optional `eligible(member,source,controller)` predicate after route matching. Supply `capture(member,source,controller,cause)` to issue capture steps in place of direct enqueuing. `Reactions.siblings(book,signals)` finds potential siblings of a set of signal names in the assembled book's publications. Collect siblings after assembling the publishers. A game can wait for the final member of a group, then process only new capture records in each indexed journal window.

Use `require("lua.standard").replacement(name,spec)` to build a typed procedure. Supply `params`, `result`, `initial`, a list of candidate `bindings`, a `chooser`, a pure `applies(binding,current)` expression and a `decide(binding,current)` expression returning the next proposal. After each decision the procedure reads live bindings again, excluding every identity already considered even on a decline. Both `bindings` and `chooser` accept expressions or builders taking the current proposal. Decisions are protected during input. The optional `limit` bounds the number of decisions. See the [destination and authority change test](../tests/features/intervention/proposals/replacement_live.lua). The game supplies optional decisions, consumption and evidence. See an overlay implementation.

## Resolution rules

Use `R.resolution` from `lua.standard.rulebook` when priority depends on the kind of pending work. This example assumes the game declares the four named procedures or Abilities and a boolean field called `protected`.

```lua
local policy = R.resolution("Settle", {
    tiers = {{"Protect", "Response"}, {"Penalty"}, {"Reward"}},
    tie = "oldest",
    cancelWhen = function(work)
        return a.both(a.matching_at(work, "Penalty"),
            a.get(a.owner_at(work), "protected"))
    end,
})
local book = D.compose(game, policy)
```

The runtime groups pending positions by operation. Selection spends one step per distinct pending operation type and seeks the eligible positions within each group. Copies, rewrites, cancellations and rollback update the same index. Resolving several entries repeats selection because intervening rules can add or remove work. Bound a single input's work accordingly. A checkpoint requires its original compiled catalog. Games upgrading from the earlier interpreted ranking policy should finish existing matches on their original engine and rulebook.

The first tier takes precedence. Choose `"oldest"` or `"newest"` for ties across all items in a tier. Each operation belongs to one tier. A duplicate rank fails during construction and an unknown operation fails compilation. The optional `cancelWhen` builds a read-only query over the selected event. The game decides when a command may invoke `a.invoke("Settle")`.

- `Settle.next` returns the selected event or the opening sentinel for an empty queue. Inspect the event with `s:work(event)`.
- `Settle` chooses again and cancels or resolves exactly one item. An empty queue refuses with `Settle.empty`. Any unranked pending item refuses selection with `Settle.unranked`, preserving the queue.
- The policy examines the current queue on each invocation. Its work grows with queue depth and the number of ranked operations and uses the ordinary instruction budget. Rules that always resolve the newest item can call `a.resolve()` directly.

The [resolution test](../tests/features/timing/execution/resolution.lua) covers both tie orders, a new response, cancellation, restore and replay. The [addressed work test](../tests/features/queue/control/addressed.lua) shows how to inspect or change a specific item by event.

## Try the example

Save this as `inventory-host.lua` in the Strata directory. After [building the library](start.md#build-and-run), run `luajit inventory-host.lua build/libstrata.dylib` on macOS or `luajit inventory-host.lua build/libstrata.so` on Linux.

```lua
local S = require("lua.strata")
local game = dofile("../../examples/strata/inventory.lua")
local s = S.open(arg[1], game)

assert(s:submit(1, "Store", {3, 2, 2}))
assert(s:query_items(1, "Pack.at", {1, 2, 2})[1] == 3)
assert(s:submit(1, "Wear", {3}))
assert(s:query(1, "Loan.remaining", {3}) == 2)
assert(s:submit(2, "EndRound", {}))
assert(s:submit(2, "EndRound", {}))
assert(s:query(1, "Vault.contains", {1, 3}) == 1)
```

The game chooses a two-round equipment loan. A voluntary return cancels the deadline. Expiry finds the wearer through the inverse relationship and transfers the item to that hero's vault. The same item identity survives every transition.

## Creation and inheritance

Use [Creation.catalog](../lua/standard/creation/catalog.lua) to seed independent instances of the same definition at match setup. The game declares the membership reference field, the shared definition and the starting member values.

```lua
local fleet = S.Creation.catalog{entities={{id=1}}, memberOf="vehicle"}
fleet:define("van", {seats=4}, {{power=7}, {power=3}})
local van, model, key = fleet:instance("van")
van.seats = model.seats
local second = fleet:instance("van")
second.seats = model.seats
local entities = fleet:finish()
```

Declare the fields for these rows in the game. A reference Field symbol also works for `memberOf`. Define every model in stable order, including models absent from the current deal. Each call to `instance` returns the physical row, shared record and numeric model key. Supply an existing ID as the second argument to bind a preallocated seat. Other setup libraries can append dense rows until `finish()`, which closes the catalog and returns the entity list. Treat row IDs as identities, never array positions after that point.

For a fixed catalog, instance order and other setup entities, the number of members on a hidden instance cannot shift another instance's members or the next runtime creation. The [catalog test](../tests/features/state/creation/contract_creation_catalog.lua) swaps models with zero, one and two members and spends a member on only one copy.

### Runtime creation

Compose `S.Creation.library()` once with the factories in a rulebook. Each factory returns a new reference. Use one positive unique template key for a printed definition or a live reference for a copy. A failed `Print.allowed(key)` check needs no allocation.

```lua
local printVehicle = S.Creation.define("Print", {
    params="key:int",
    template={field="blueprint", key=a.arg("key")},
    inherit={"rating", "charge"},
    initial=function(c)
        return {{"model", c.model}, {"driver", c.controller}}
    end,
})
```

The game declares the indexed field, template entities and destination fields. For a live duplicate, replace `template` with `copy=a.arg("subject")`, declare `params="subject:ref"` and supply a model expression if needed. Choose each inherited field once. Use `initial` for overrides or values read at a prior event. A copied reference still points at the same entity. Allocate independent dependents in `install(c)` before `Creation.created` is emitted. Use `enter(c)` for subsequent game actions.

The [vehicle example](../tests/features/state/creation/creation.lua) combines a historical rating, current charge, fresh attachment and a different driver. It suspends for input and restores before retiring the source.

A trusted host can call `S.Creation.inspect(session,actor,id)` after retirement. The basis is the template identity or immediate copy source. The origin identifies the creator and defaults to the controller. The receipt identifies the creation, while work identifies the enclosing occurrence when present. Query `Creation.from(basis,ordinal)` or `Creation.byWork(work,ordinal)` for receipts starting at 1, newest first. Release dependents according to the game rules and call `Creation.retire(instance)` to record the end of the lifetime. Seeded entities without creation receipts return no creation snapshot.

## Presence and lifetime

A presence identifies one stay by its entry event. An existing piece can spawn again. Creation and retirement still own the identity's lifetime.

```lua
-- A disposable probe retires after leaving. Ships can return to the dock.
local dock = S.Presence.define("Dock", {
    temporary=function(unit) return a.get(unit,"probe") end,
    departed=function(unit,visit) return {a.emit("Sailed",unit,visit)} end,
})
local service = S.Once.define("Service", {boundary=dock.current})
local game = S.compose(setup, S.Creation.library(), dock, service, {definitions={
    D.fact("Sailed","unit:ref visit:event"),
    D.command("Arrive","unit:ref",{dock.spawn(a.arg("unit"))}),
    D.command("Depart","unit:ref",{dock.despawn(a.arg("unit"))}),
}})
```

The [dock test](../tests/features/state/creation/presence.lua) supplies the fields, service rules and authority. An allowance using `dock.current` is unavailable outside a visit. Compose the Creation library once when using temporary retirement. The default presence persists after departure.

* `spawn` establishes the visit and applies optional `enter(unit,entry)` writes in one batch. Use `initial(unit,entry)` to give a preplaced subject its first opening. A game supplying `externalEntry=true` must pass a fresh nonzero opening event to every spawn.
* `despawn` captures the visit, clears presence, runs `departed` and finishes the captured visit. A return during departure publication finishes the prior release before opening the next stay. A departing temporary subject cannot return. The optional `release(unit,visit)` is mandatory once started. A suspended release blocks a competing spawn until it completes.
* With `split=true`, the enclosing rule owns publication. Capture `dock.current(unit)` before calling `dock.leave(unit,writes)`, then call `dock.finish(unit,capturedVisit)` after publication. Stale or repeated cleanup leaves later stays alone. Quali's departure uses this form to settle simultaneous departures before the first reaction.

Inspect `session:record("Presence","Dock")` for the fields and operations. Supply existing `present`, `entry` and `closing` fields to share canonical storage. The latter two store events.

## Relationships

Use an existing reference field when the subject already identifies the related party. A relation declared with `field` supplies the pair predicate and an indexed inverse. Both respect the endpoint concepts, including when an unrelated object has the same default field value.

```lua
local owns = objects:relation("Owns", {from=Person, to=Tool, field=owner})
local held = owns(person, tool)
local tools = owns.members(person)
local rights = S.Relationship.define("Inspect", {from=Person, to=Tool})
```

Here `owner` is a reference Field. Use `where=function(origin,subject) ... end` for a computed relation. Quali uses the field form for OwnedBy and Ally and a predicate for Enemy. A computed predicate alone supplies no list to enumerate.

Inspection rights are independent stored links. Compose `rights` once with the definition group. Call `rights.attach(person,tool)`, `rights.detach(person,tool)`, `rights.allowed.attach(person,tool)`, `rights.contains(person,tool)`, `rights.members(person)` and `rights.owners(tool)` directly. Several people may inspect the same tool. The [vehicle example](../tests/features/state/membership/relationships.lua) exercises both kinds of relation.

## Attachments and inherited fields

Use `S.Attachment.define` for a dependent with one host. Reserve a live reference for the unbound state. A game can use an independent ordered container for placement and supply the same read policy for current and historical queries.

```lua
local modules = S.Attachment.define("Module", {
    unbound = 7,
    requires = {{"vehicle", a.get(a.arg("host"), "vehicle")}},
    follow = {{
        field = "pilot",
        release = function(item) return a.get(item, "owner") end,
    }},
    move = {},
})
```

Compose `modules` once. Use `modules.attach(member,host)`, `modules.detach(member)` and optional `modules.move(member,host)`. Check `modules.allowed.attach(member,host)` or the matching move or detach predicate. The generated program names remain `Module.attach`, `Module.attach.allowed` and so on. The rulebook grants authority.

Use `modules.assign(host,"pilot",newPilot)` to change a host field and its direct dependents in one batch. For a game that already changed several fields, `modules.refresh(host)` synchronizes all borrowed fields. A raw field write by itself does no propagation. Use `modules.origin(item)` for the current host or the item itself when unattached. `modules.originAt(item,event)` makes the same decision at an earlier event. This supplies an origin without granting spatial membership.

```lua
local mount = S.Attachment.define("Mount", {
    unbound=8, move={},
    container={zone=rack, owner=owner},
    follow={{field=user, from=pilot, release=owner}},
})
```

Here `rack` is an ordered Zone and the other values are Field declarations. A vehicle's owner supplies the rack. Omit the container owner for a rack on the vehicle itself. The owner must remain stable while attached. Transferring to another vehicle with the same rack preserves position even when the rack is full. Across racks the member leaves one and appends to the other. Its user follows the vehicle's pilot and reverts to its own owner on release.

Ordinary attachment evaluates the zone's add requirements in the attachment action. Both sets of checks reserve from one pool. On success the attachment spends the selected grants once and records each use in its own action scope. [Container permission test](../tests/features/state/attachments/container_permission.lua)

If attaching must also free an existing location, use `container.transfer=true` and supply the source release in `prepare` or `writes`. The attachment action owns admission for this custom transfer. Strata checks endpoint types and capacity and enforces exclusion on the completed writes. The game supplies any source-specific checks and facts. Quali Skills use this form and send released Cards to their own owners' Memories.

`Module.isAttached`, `Module.host`, `Module.indexed` and `Module.members` read the same host field. Use `Module.hostAt(member,event)` and `Module.isAttachedAt(member,event)` to inspect the same binding at an earlier event. An unbound member returns the reserved reference from `hostAt`. An `order(host,read)` policy supplies a candidate list for ordered membership and enables `Module.membersAt(host,event)`. Use `read` for every field involved in that ordering. The rulebook owns any additional container writes. Operation-specific `writes` join the binding change and inherited values in one native batch.

Inspect `session:record("Attachment","Module")` for action names, receipt names and binding lookup. `Module.binding(member)` returns the latest live attachment or transfer event. For a parameterless detach policy, `Module.release(members)` processes a captured list in order and skips bindings released or replaced during cleanup. The [borrowed module](../tests/features/state/attachments/attachment.lua) demonstrates a transfer across owners and a reaction that saves another attachment during release. Quali Skills supply their own keywords, events, ordered Zones and destination rules.

When a choice can suspend before cleanup, capture the members and `a.cursor()` together. Use `modules.releaseAt(members,cutoff)` to exclude any binding made after capture, including reattachment to the same host. For a container or custom ordering policy, `mount.releaseHosts(hosts,cutoff)` reads each host's earlier members in host order. Quali departures use this after transferring the whole group.

## Directional range

A [warehouse scanner](../tests/features/space/patterns/pattern.lua) uses a footprint of authored points. A rule can list parcels or recheck one parcel without building that list.

```lua
local scan = S.Space.pattern("Scan", {
    grid = "Warehouse", params = "unit:ref mask:int", origin = a.arg("unit"),
    x = "aisle", y = "bay", fx = "along", fy = "across",
    forward = "reach", right = "side", points = a.lookup("mask", a.arg("mask")),
    active = a.lt(0, a.arg("mask")),
    where = function(item) return a.get(item, "parcel") end,
})
```

Compose the declaration with `S.Space.grid("Warehouse", {width=1000, height=1000})` and the game's fields. Query `Scan(unit, mask)` for distinct identities in footprint order or `Scan.contains(unit, mask, subject)` for one membership test. Both rotate each offset using the origin's facing, clip to the optional grid and apply the same filter. Projection uses paired coordinate indexes. `order="identity"` sorts by identity instead. Inspect the query names with `session:record("Pattern","Scan")`.

For constant offsets, `S.Space.project{origin=unit, offsets={{forward=1,right=0}}, where=filter}` builds an inline coordinate lookup. Supply bounds through the filter for this form. The game chooses valid facings, target policy and visibility.

For a field that selects an offset list, declare `S.Space.offsetRange("Awareness",{zone=V.Arena,field=V.Field.Pattern,fx=V.Field.FacingX,fy=V.Field.FacingY})` and compose its `:build(patterns)`. The field holds a pattern key. `Awareness.cells(origin)` projects cells and `Awareness.members(origin,card)` projects occupants using the card's footprint and the origin's position and facing.

A grid with members can opt into `publicTransitions = true`. With this option, `grid.zone.departed` and `grid.zone.moved` are Fact symbols. Their public fields come from the existing transition signatures. Pass the symbols directly to history calls, or use `.name` for a string. By default the facts have no public field description. The option does not grant players access to the journal. An ordinary relocation can publish both facts. Inspect the owning action to distinguish removal from displacement. See [Chess2](../../../examples/chess2/tests/consequences.lua).

## Searching a material grid

With a table-form `S.Grid`, pass the assembled book and a command or boolean query with `source:ref` and `target:ref` to [grid:search](../lua/standard/space/patterns/search.lua). Build the search once after composing the rules. Rebuild it if the definitions change.

```lua
local candidates = grid:search(book, Send)
local cells = candidates(session, source)
```

The search follows initial guards and direct pair queries. It uses the existing cell indexes for lines, offsets and advances. An unknown alternative keeps all cells. A later guard after a state change cannot narrow the initial search. Always run the actual query or command probe to check legality.

A trusted host can specialize a search by passing the source expressions `{selector=kind, orientation=forward}` as the last argument to `grid:search`. Supply their values from the same position as `candidates(session, source, kindCode, sign)`, with a sign of 1 or −1. Omit unavailable values to keep all possibilities. The [conveyor example](../tests/features/space/grid/contract_grid_search.lua) uses direction alone. To use the same candidates inside the rulebook, pass `query` with a query symbol and compose the returned definition into the book. The query takes `source:ref` and returns a list of cells. [Chess2](../../../examples/chess2/rules/game.lua) supplies `selector` and `orientation` as source expressions. When using a selector, pass `items` in code order starting at 1. Unknown codes or directions conservatively keep every cell. An optional `when` predicate explicitly excludes sources by returning an empty list when false. The command still decides legality.

## Shared grid zones

Use a shared grid zone for addressable cells with zero or more occupants. A zone with an ordered list per owner and one item per slot uses the separate placement rule in the next section.

```lua
local S=require("lua.standard")
local objects=S.Definitions()
local meadow=objects:gridZone("Meadow",{cell="Tile",member="Animal"})
local shape={width=3,height=2}
local entities={}
S.Zone.populate(meadow,entities,shape)
local game=S.compose({entities=entities},objects:library(),meadow:build(shape))
```

The cell objects have stable row-major identities. Each member uses the zone's presence field and coordinate fields. The game controls entry and exit. Grid movement uses the same fields for validation, mutation and evidence. The standard library reads the same fields through native indexes. An optional `exclusive` claim lets membership exclude simultaneous placement in an ordered zone.

| Author expression | Result |
| --- | --- |
| `meadow.cells()` and `meadow.members()` | All Tile identities and all Animal identities respectively |
| `meadow.cell(item)` and `meadow.contains(item)` | Tile and Animal membership predicates |
| `meadow.located(item)` | A cell or member of this grid with coordinates inside the board |
| `meadow.distance(a,b)`, `meadow.adjacent(a,b)`, `meadow.same(a,b)` | Grid distance, a single step or the same cell. An absent endpoint gives −1, false and false respectively |
| `meadow.neighbors(item)` | Adjacent cells in direction order for a cell or occupant. The declaration can name this query with `neighbors` |
| `meadow.offsetCells(item,dx,dy)`, `meadow.offsetMembers(item,dx,dy)` | Addressed cells or occupants. An absent origin or out-of-bounds offset gives an empty list |
| `meadow.occupants(tile)` and `meadow.cellsOf(animal)` | Occupants of a Tile and the current location of an Animal, with an empty list for an invalid subject |
| `meadow.at(x,y)` and `meadow.cellsAt(x,y)` | Members and cells at a coordinate |
| `meadow.blockers(x,y)` and `meadow.clear(x,y)` | Blocking members and whether a coordinate is in bounds with no blockers |
| `meadow.unoccupied(tile)` | True for a cell without blockers. False for an invalid cell |
| `S.Space.range(meadow,origin,radius)` | Members in the inclusive radius, in identity order. Supply `{cells=true}` to project cells |
| `S.Space.within(meadow,origin,target,radius)` | Direct distance comparison using the declared adjacency |
| `S.Space.neighbors(meadow,tile,{members=true,center=true,order="identity"})` | Members on or adjacent to the Tile in identity order |

Pass `{traits={Flight,Tiny}}` as the second argument to `meadow:build` to apply live predicates. A trait with `ignoreOccupancy=true` allows its bearer to enter an occupied cell. A trait with `nonblocking=true` allows other members to enter its cell. Both still respect grid bounds. A `suppressedBy` predicate removes that trait's grants while active. See the [independent grid test](../tests/support/grid_zone.lua) and Quali declarations.

By default every member blocks. Supply `blocks=function(member,policy) ... end` in the zone and pass your policy to `meadow:build(shape,policy)` to change the predicate. A nonblocking member remains in occupant and range queries. For oriented footprints use `patterns:project("Reach",{zone=meadow,result=meadow.cell})` or choose `meadow.member`. The zone supplies coordinates, bounds and membership.

```lua
local Grid=S.Space.movement
local hop=Grid.move(meadow,"Hop")
local swap=Grid.exchange(meadow,"SwapAnimals")
local place=Grid.place(meadow,"PlaceAnimal")
```

Compose the resulting fragments into the rulebook. Move takes a unit and displacement, checks membership, bounds and clearance, and publishes departure and movement together. Supply `permission` to replace ordinary clearance with an extensible permission. Exchange takes two distinct members. Place takes a member and cell. Both allow shared cells by default and accept additional `requires` checks. Only a changed position produces a departure. Use `Grid.inspect(session,meadow,departure)` to read the action, subject and both coordinates from the original publication even after later moves.

For direct session inspection use the query handle's `.name` with `query` or `query_items`. See the [independent grid test](../tests/support/grid_zone.lua). This design allocates an entity per addressable cell. For large implicit spaces, use `S.Space.grid` directly.

### Destinations and traversal

`Grid.destinations(meadow,"Hop",animal)` filters adjacent cells through `Hop.allowed`. Pass a fourth argument to supply an ordered list of candidate cells. Use `Grid.to(meadow,"Hop",animal,tile)` to submit the same displacement to the action. Quali movement adds its own rule for self-directed movement.

```lua
local paths = S.Space.traversal("Paths", {zone=meadow})
local nearby = paths.reachable(animal, 3)
```

Compose `paths` with the board. The query visits material cells breadth first in neighbor order, excludes the starting cell and returns each reachable cell once. Each crossing costs one step. The default permits unoccupied cells. Supply `enter=function(origin,fromCell,toCell) ... end` to replace that rule. The predicate sees the same board throughout. No movement, spending or hypothetical changes occur. A wall can put a cell geometrically two steps away at the end of a four-step detour. See the [surveyor test](../tests/features/space/grid/spatial_membership.lua).

## Executable declarations

`S.Symbols.executable(kind,name,spec)` associates a setup-time `build` function with the declaration. An optional `call` function adapts the arguments a card author supplies. Both receive the declaration as their first argument. Actions and queries default to invoking that same symbol. The native program and detached catalog carry data only.

Use the symbol in the rule constructor, then run `graph:programs(book)` after composition to index calls, guards and permissions. Move and the tests demonstrate a permission extended by live statuses.

### Publishing declared Actions

Use `R.publish` once on the assembled trusted rules, including operations generated from the catalog. Install restricted effects and index the resulting programs afterward. This lets a game reuse isolated fragments without installing match-specific admission or intervention rules in each one.

```lua
local R = require("lua.standard.rulebook")
local D = require("lua.standard.definition")
local S = require("lua.standard")
local a = require("lua.author")
local load = S.Symbols.define("Action", "Load", {public=true, present={"ship", "tug"}})
local shipment = R.action(load, {
    params="ship:ref tug:ref amount:int",
    requires={{"amount", a.lt(0, a.arg("amount")), reason="empty shipment"}},
    apply={a.set(a.arg("ship"), "cargo", a.arg("amount"))},
})
local book = R.publish(D.compose(setup, shipment), {
    present=Docked,
    intervention=function(action)
        if action==load then return a.guard(a.lt(a.arg("amount"), 5), "overloaded") end
    end,
})
```

Here the setup supplies the `Docked` predicate and cargo field. Each listed input must be a distinct reference parameter. Presence applies to the operation and any generated decision. A decision answers whether the proposal is admissible. A legal proposal can still encounter an intervention. A policy can return `veto.intervene(kind,subjects)` to use the existing [veto](../lua/standard/intervention/veto.lua) mechanism.

Public Actions default to Action scope. Existing scopes survive, generated checks remain private and no new player command is created. Visibility here controls calls from restricted content. Trusted rules can use isolated private operations without installing match policies.

* Ordinary `R.action` publishes its operation and decision by default. Setting `public=false` on either the declaration or the operation keeps both private through publication.
* For an operation with `present` inputs, requested exports wait for `R.publish` to bind the presence predicate. Before that, the operation and decision are unavailable to restricted content through either named calls or the native compiler.
* Creation, transfer, attachment and distribution default to private. A public Action handle can expose the operation alone. Pass `public=true` in its construction options to expose the decision too. An explicit refusal still wins.

[Typed calls](../tests/features/authoring/composition/typed_evidence.lua) work in `C.measure` and `C.capture`, including when the occurrence is a declared Fact. `S.Distribution.define` and `S.Prefabs.deal` accept an Action handle as their first argument. Keep strings for name-based references. Where a program has a nominal owner, a different declaration with the same spelling fails during linking. [Authority tests](../tests/features/authoring/actions/action_authority.lua) cover publication, inspection and direct compilation.

For custom procedures use `D.proposal` when an intervention is meaningful. `D.admit` adds entry checks to a copy. `D.intercept` adds a step after all checks and previous interventions, ahead of application. Reapplying a bound match policy rejects at setup. See the [loading dock](../tests/features/authoring/actions/action_publication.lua) and both Quali loaders.

## Declare structure and policy

```lua
local L = require("lua.standard")
local grid = L.Space.grid("Layout", {width=1000, height=1000})
local pack = L.Zone.define("Pack", {
    owner="Hero", accepts="Item", exclusive="Location",
    grid=grid, capacity=3, visibility="self",
    export={at=true, contains=true},
})
local gear = L.Relationship.define("Gear", {
    from="Hero", to="Item", exclusive="Location", capacity=1,
})
local equip = L.transfer("Equip", pack, gear, {public=true})
local book = L.compose(setup, grid, pack, gear, equip)
```

The setup supplies entities, the Hero and Item predicates and the commands that can initiate play. The short example grants any admitted Ability permission to equip between eligible owners. The [complete example](../../../examples/strata/inventory.lua) also requires that both endpoints belong to the actor.

Each instance is identified by a definition and an owner reference. The same Layout can serve many packs. A shared battlefield can use one owner entity. Each Zone defaults to its own exclusion group. Give multiple declarations the same group to enforce a single location across all those fields and owners. Relationships permit several owners unless given an exclusion group. Capacity limits the outgoing list per owner. A zero or omitted capacity uses the native list limit of 65,536.

| Family | Generated vocabulary | Contract |
| --- | --- | --- |
| Zone | `members(owner)`, `owners(member)`, `contains(owner,member)`, `assigned(member)`, `add`, `remove` | Preserves insertion order. Inverse reads return ascending owner IDs. Assigned covers the entire exclusion group. Add and remove publish entered and left facts. |
| Relationship | Same reads, `attach(owner,member)`, `detach(owner,member)` | Directed links with optional endpoint concepts. Assigned requires an exclusion group. Publishes attached and detached facts. Both endpoints must be detached before retirement. |
| Space | `inside(x,y)`, `cell(x,y)`, `x(cell)`, `y(cell)`, `distance(x,y,toX,toY)`, `adjacent(x,y,toX,toY)` | One-based rectangular grid. Invalid cell conversions return zero and invalid distances return −1. Orthogonal adjacency uses Manhattan distance. Set `adjacency="diagonal"` for Chebyshev distance. |
| Time | `stage()`, `is.<stage>()`, `enter.<stage>()`, duration `start(subject,ticks)`, `remaining(subject)`, `cancel(subject)` | A named stage occurrence advances the matching durations. Each duration definition has one renewable deadline per subject. |

Every callable is prefixed with its declaration name. A grid-backed Zone adds `at(owner,x,y)`, `cell(member)` and `move(owner,member,x,y)`. Add takes owner and member plus x and y when placing on a grid. Remove takes owner and member. An invalid coordinate gives an empty at result. A move requires a vacant destination in that owner's grid. It preserves list order and emits moved with both cell numbers. The game supplies movement costs, path restrictions and exceptions.

A transfer takes `from, to, member` plus destination coordinates when needed. It checks source membership, destination concepts, exclusivity, capacity and placement. It batches the field changes and publishes both facts together before either reaction runs. A transfer is its own action. Add any action-specific tests to the transfer's `requires` list. The standalone add and remove actions have separate permissions. Use `requires={move={...}}` on a Zone to supply checks for that operation. The lists use the standard [action requirements](rulebook.md) and run before structural checks.

## Ordered zone edits

Pass the owned zone returned by `definitions:zone` directly to `S.transfer`. The handle exposes `members`, `owners`, `contains`, `assigned`, `add`, `remove` and the fact names `entered` and `left`. Use `a.invoke(yard.add, owner, crate)` for a trusted addition. A transfer can combine a symbolic zone and a traditional fragment, including an owned grid with slots. A shared grid has no owner list.

```lua
-- Keep staging private and check the dispatcher before loading a crate.
local yard = definitions:zone("Yard", {
    owner=Depot, accepts=Crate, exclusive="Place", visibility="self",
})
local van = definitions:zone("Van", {
    owner=Depot, accepts=Crate, exclusive="Place", capacity=1,
})
local load = S.transfer("Load", yard, van, {
    requires={{"dispatcher", a.eq(a.actor(), a.arg("from"))}},
})
```

Compose `definitions:library()` and `load` once. The following builders each produce one step for an enclosing rule. That rule supplies authorization and decides what to publish.

| Step | Behavior |
| --- | --- |
| `S.Zone.shuffle(yard, owner)` | Shuffle in place using the native replayable random stream. |
| `S.Zone.reorder(yard, owner, chooser)` | Collect the full order privately. Commit only if the owner's original order still matches. |
| `S.Zone.reorderPrefix(yard, owner, ordered)` | Require a permutation of the first `count(ordered)` live members. Preserve the entire suffix. |
| `S.Zone.reorderPrefix(yard, owner, ordered, {destination=van, count=n})` | Append the first `n` of that permutation to the same owner's destination. Keep the rest in the chosen order ahead of the suffix. |

The split is a trusted list edit for distinct lists with matching owner and member types and no grid placement. It checks count, uniqueness, current prefix membership and capacity. The enclosing rule controls which prefix may be disclosed or requested. Use `S.transfer` when each move needs admission checks, placement or paired departure and arrival facts. Quali's Timeline publishes one result for the entire edit.

A stale full reorder reports `ordering changed` at commit. A rejected direct command answer leaves the choice pending. Games allowing competing edits must provide a way to restore the original order or handle invalidation in the enclosing ability. The [depot test](../tests/features/state/membership/ordered_zones.lua) restores the session, rejects a stale answer and completes the choice after a compensating interrupt.

## Decide what authors and players can see

Zone, relationship and duration operations are private to trusted game code by default. Select exports by suffix. A transfer needs `public=true`. Exporting an action includes its boolean `.allowed` query. Grid geometry and clock stage reads are exported. Clock entry stays private. Use `Content.interface(book)` for named calls such as `api.Equip{from=hero,to=hero,member=item}`.

The trusted host can inspect all queries and declarations, including `s:record("Zone","Pack")`. Projection visibility governs fields. A trusted viewer must also limit queries and reasons supplied to the player. The [headless decision API](decisions.md) can probe a rule directly or preview a full command with any redirections.

```lua
local denied = s:probe(1, {
    {query="Pack.move.allowed", args={1,3,1001,1}},
})[1]
-- With item 3 in hero 1's pack, denied.reason is "Pack.outside".
```

## Schedule by named occurrences

```lua
local clock = L.Time.clock{
    name="Round", subject=a.ref(1), field="round", initial="end",
    stages={{name="end", code=1, from={"end"}}},
}
local loan = L.Time.duration("Loan", {clock=clock, stage="end"})
```

Use `S.Time.expiration(name,{event=...,field=...,value=...,since=...,apply=...})` for a group of registrations tied to a boundary. The `.pending()` query shows the current indexed bucket. At the event, Strata freezes registrations whose `since` field predates that event and whose optional `where(item)` holds. The `apply(pool)` builder supplies the treatment. A nonempty group publishes `.expired(boundary,items)`. Temporary control uses this contract.

For [reservations by depot and category](../tests/features/match/scheduling/keyed_expiry.lua), declare the key once on the expiration. The pending query and the treatment use the same native lookup.

```lua
local reservations = S.Time.expiration("Reservations", {
    event="Closing", settled="Closed", params="depot:ref kind:int", since="reservedAt",
    candidates=a.lookup_pair("location", a.arg("depot"), "category", a.arg("kind")),
    apply=function(pool)
        return {a.each(pool, "reservation", {a.retire(a.var("reservation"))})}
    end,
})
```

Each parameter names a field of the opening event. A trusted caller can inspect `Reservations.pending(depot,kind)` and discover its signature through `session:record("Expiration","Reservations").params`. Supply either a list expression in `candidates` or a `field` and `value` pair. The pending list shows current candidates, including any renewals. Treatment reads the keys from the opening occurrence, then tests age and `where` at settlement. A reference used as a key must still be live when queried.

For [cleanup after responses](../tests/features/match/scheduling/settled_expiry.lua), supply `settled="Closed"` in the expiration specification or use `Bindings.expire_at("Clean","Window",scope,where,"Closed")`. The game publishes `Closed(boundary:event)` with the original `Window` occurrence once it has finished processing that window. Strata verifies the event kind and precedence. It selects surviving registrations at closure, applies the original opening cutoff and records that opening on the receipt. The rulebook owns the pairing of each closing event with its opening. [Grant expiration](../tests/features/intervention/bindings/lifetimes.lua) uses the same cutoff with a shared `Binding.expired` receipt.

The initial cursor emits no boundary. Calling `Round.enter.end` publishes `Round.end.beginning`. Each start sets the deadline relative to occurrences already published. Positive ticks are required. A new start replaces that subject's previous deadline. Expiration clears the deadline before publishing `Loan.expired(subject,boundary)`, so a reaction can renew it. Subjects due together are visited by ascending ID and rechecked after intervening reactions. Retired subjects drop out of the live index.

### Delayed and recurring effects

```lua
local pulse = L.Time.schedule("Pulse", {event="TurnBegan", key="unit", interval=2})
-- Compose pulse with the rulebook. Use this step inside an action.
local arm = pulse.start(unit, 1, 3)
```

Use `pulse.allowed.start(unit,1,3)` for the preview and `pulse.fired` as the listener signal. Both schedules and durations give rules `.remaining(unit)`, `.allowed.cancel(unit)` and `.cancel(unit)`. A queued schedule supplies `.enqueue` and `.allowed.enqueue` in place of start. These authoring handles preserve the original export policy.

Here `TurnBegan` has a `unit:ref` argument. The next turn of that unit fires the first pulse. The third and fifth turns fire the others. Omit `key` for a shared count or supply `clock` and `stage` instead of an event. Each start replaces that subject's registration. A use count of zero repeats until cancelled.

Query `.active`, `.remaining` (ticks) and `.uses` by subject. A firing advances or clears the schedule before publishing `.fired(subject,boundary,origin,final)`, so a listener may renew it safely. The boundary is the exact triggering occurrence and origin identifies the start. Use `.cancel(subject)` for a `.cancelled(subject,origin)` receipt or include the writes from `pulse.clear(unit)` in a larger cleanup batch. [Schedule tests](../tests/features/match/scheduling/schedule.lua) · Quali Main skip

### Queue independent grants

Use `L.Time.schedule("Waiver",{event="Used",key="desk",queued=true})` when each occurrence consumes one distinct grant. This policy generates `.enqueue(subject)` in place of `.start`. It takes one grant per matching occurrence, oldest first. An interval other than one is invalid. The indexed `.enqueued(subject,origin)` facts retain the source of every registration. The next source is available through `.origin(subject)` or zero when inactive. The default renewable schedule also supports this query.

`.cancel` clears the whole outstanding registration for that subject and identifies its oldest source. An individual firing identifies exactly which registration paid. See the [recurring inspection example](handbook/loops.md) and [queued grants test](../tests/features/match/scheduling/handbook_loop.lua).

## Cost and boundaries

Membership lists are canonical. Native inverse and exclusion indexes store entries for actual links and rebuild from saved fields. Boolean containment and assignment take a tree lookup. Listing owners also costs the number of results. Ordered list updates still copy the list. The board allocates no entity per cell. Placement and deadlines use existing [scalar indexes](performance.md), with an entry per live entity per indexed field. Occupancy filters matching cell numbers by owner. Many owners using the same coordinates can make that bucket large. Expiry visits only the matching deadline bucket.

Use generated operations for placement and rules. Trusted raw writes to registered lists still enforce uniqueness, capacity, liveness and exclusion. A raw write can bypass concept gates, coordinates and gameplay publications. Changing the membership declarations changes checkpoint compatibility.

The placement helper covers rectangular single-occupancy placement. Pathfinding, multi-occupant policy and cascading detach require additional game rules. See [ability timing](#ability-lifecycle-and-timing) for ordering simultaneous reactions.
