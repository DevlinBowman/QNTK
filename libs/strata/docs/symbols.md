# Symbolic definitions

[Documentation](README.md) · [Rulebook](rulebook.md) · [Targets and selections](targets.md)

Pass self-contained executable declarations directly to `S.compose` on the standard library, as in `S.compose(base, Draw, Discard, Shuffle)`. A builder can return a single native definition or a rulebook fragment. A declaration that needs specific inputs still takes those inputs explicitly, for example `Move:build(policy)`. See the [composition tests](../tests/features/authoring/catalog/definitions.lua).

When you call `graph:compile(book)`, Strata follows executable references in programs and rules, including references made by their builders. A shared dependency is built once. Simply describing a symbol for inspection does not run its builder. A bare string cannot supply a missing implementation.

If one builder needs match data or supplies several queries, register it once. For example, `graph:provide(Area, function(symbol) return symbol:build(board) end, Contains)` lets either query request the same fragment. A missing promised query or a different declaration with the same identity is a compilation error. See the [working example](../tests/features/authoring/composition/declaration_assembly.lua).

Use a declaration when two pieces of game data need to refer to the same thing. Use a binding when a particular action needs to refer to an input more than once.

```lua
local S = require("lua.standard").Symbols
local a = require("lua.author")
local Parcel = S.define("Concept", "Parcel")
local Depot = S.define("Concept", "Depot")
local Transfer = S.define("Operation", "TransferCustody")
local Deliver = S.define("Action", "Deliver")
local parcel = S.binding("parcel", Parcel)
local to = S.binding("to", Depot)

local graph = S.catalog()
local delivery = graph:action(Deliver, {
    inputs = {parcel, to},
    requires = {
        {"authority", a.eq(a.actor(), a.get(parcel, "carrier"))},
        {"capacity", a.lt(0, a.get(to, "room")), parameter = "to"},
    },
    apply = {a.invoke(Transfer, parcel, to)},
})
```

The [complete game](../../../examples/strata/courier/game.lua) supplies the concept predicates, fields, transfer procedure and public commands. It adds a second action with different authority, publishes separate facts and awards credit only for delivery.

## Compose instructions and publish named fields

Use `D.invoker(definition)` to call a query or procedure from its actual declaration. With `D = require("lua.standard.definition")`, a fact also supplies the order for its named inputs.

```lua
local Sent = D.fact("Sent","source:ref destination:ref")
local sent = D.publish(Sent,{destination=target,source=origin})
local body = D.steps(a.let("sent",sent), extraSteps, finishStep)
```

`D.publish` returns the expression for the emitted event. Use `D.emit` for a statement when no later step needs its handle. Both require every declared field and reject unknown names. A typed fact keeps its declaration. [The standalone example](../tests/features/authoring/actions/contract_named_publication.lua) checks two same-typed inputs in different positions, a false value and replay.

`D.steps` accepts individual instructions and dense instruction lists in order. It preserves existing application links and introduces no execution boundary. Use a declared operation or application for a distinct traceable action.

## Conditional facts

`S.Rule "Replacement" {on=Replace, when=hasStock, publish="Replaced", fields={old=stock}}` declares a Rule and exposes its Fact as `Replacement.publish` when assigned to `Replacement`. Supply the Rule in `graph:compile`'s `rules` list. The [warehouse example](../tests/features/authoring/actions/contract_entry_rules.lua) includes two rules, a query used only in a condition and a command supplied by a provider.

- `on` names an Operation or Action by its declaration handle. Use an ordinary procedure or command with a single body and no previously bound declaration scope. Proposals and reduced implementations need their own timing decisions.
- `when` is a Strata predicate over the operation's inputs and live state. Rules execute in list order at the beginning of the body. Emitting a fact can run its reactions before the next rule. A later rejection rolls back the transaction.
- `fields` maps output names to argument reads (`a.arg`) or field reads (`a.get`). The operation signature and game fields supply the types. The compiler orders the names deterministically. Consume inputs by name.
- `publish` names the generated fact. Use the handle with `D.rule("after", ...)`. Follow `session:occurrence(session:packet_of(event)).application` to find the emitting operation and the rule that supplied this use.

## Constants from a declaration

Use `a.constant(scale,"price")` to keep a reference to the declaration that supplied a fixed integer or boolean. Reading `scale.price` directly supplies just its value. Both compile to the same native literal.

```lua
local scale = S.define("Scale", "Travel", {price=3})
local price = a.constant(scale, "price")
local total = a.add(a.arg("distance"), price)
```

The [symbol tests](../tests/features/authoring/catalog/symbols.lua) check that a command appears in the reverse index for its scale. This copies the value at authoring time. For a quantity that varies during play, use a field or a query.

## Mapping named inputs

`Content.inputMapper` resolves a named input on each listed Action at setup. The resulting function takes one authored call. A matched call gets a new argument list. Other calls pass through unchanged. The transform receives the property, original input and Action. It builds a Strata expression and never runs during gameplay.

```lua
local Content = require("lua.standard.content")
local rate = S.define("Property", "rate", {input="units", actions={Send, Store}})
local map = Content.inputMapper(book, {rate}, function(field, units)
    return a.add(units, units)
end)
local send = map(a.invoke(Send, 2, a.ref(1)))
local store = map(a.invoke(Store, a.ref(1), 3))
```

The [runnable example](../tests/support/input_mapper.lua) resolves `units` at different positions in the two signatures. Missing inputs, foreign Action handles and overlapping mappings are rejected. Each listed Action must be installed in the supplied book. A caller walking a nested expression tree decides which calls are eligible.

## Executable definitions

The [library example](../tests/features/authoring/catalog/definitions.lua) uses one declaration for each field, rule and collection.

```lua
local S = require("lua.standard")
local a = require("lua.author")
local rules = S.Definitions()
local volume = rules:field("volume", "bool", false)
local Branch = rules:participants("Branch", {seats={1,2}})
local Volume = rules:concept("Volume", {
    where=function(item) return a.get(item, volume) end,
})
local Shelf = rules:zone("shelf", {
    owner=Branch, accepts=Volume, visibility="self", capacity=1,
})
local Mine = rules:viewerList("MyShelf", Shelf)
```

Compose `rules:library()` once with the game. The generated zone operations check the owner, accepted concept and capacity. The zone name doubles as the storage key. The viewer query reads only the actor's collection. Trusted low-level writes still need their own game checks.

For inspection call `rules:declare(graph)` before compiling the assembled book. Pass a declaration directly to the procedure, query or fact constructor. Each declaration owns the generated checks for its operation. Repeated reads of one symbol by the same instruction in a compiled program produce one dependency. Authored scopes preserve individual read sites.

## Setup

Share one handle for each definition in a catalog. A second declaration with the same kind and name fails when linked. Each action owns its bindings. Another binding named `parcel` cannot stand in for the original. The action builder generates reference parameters and concept guards from the inputs. Strata checks the actual parcel and depot when evaluating a command.

For a custom authoring format, create a scope with `graph:scope(owner)`, introduce each local with `scope:bind(binding)` and link its consumers with `scope:lower(body, path)`. Use `scope:expect(binding, expectedType, path)` for references in your own syntax. This checks identity, declaration order and type, records the read and returns the local name. A declared subtype can satisfy a parent type.

For a standalone book use `local game = graph:compile(book)` after linking. This installs linked selections and publishes the index. If a larger rulebook already installs those selections during setup, merge `graph:records(book)` into its records **after** composing the last lifecycle rule. Calling `graph:records()` alone only publishes the links already collected. The native record API stores the catalog. Execution uses compiled instructions.

Read `session:record("SymbolCatalog","coverage")` on the trusted host. A true `complete` means the indexer ran on the supplied book. The `programs` count includes explicit owners and generated owners for programs that refer to declarations. A vocabulary exported without a book has `complete=false`. A marked application call requires caller and callee entries even in a partial export.

Keep the original Lua book during setup. Composing additional programs, extending permissions, publishing action policy or applying redirects rebuilds a complete index for the result. The input keeps its original users. A detached record copy supports inspection only. The coverage record changes the catalog fingerprint, so restore earlier saves with their original SDK and catalog.

### Preserve a composed use

A definition can appear twice in a single program. Give each application a site local to its owner. Register its parent first. An authoring library does this as it expands a composition, before linking the generated fields.

```lua
local Fee = S.define("Cost", "Fee", {literals={amount="integer"}})
local bind = scope:application("shipping", Fee, {values={amount=3}})
bind("payment", "charge")
local payment = a.invoke(Debit, a.arg("buyer"), S.argument(Fee, "amount"))
local linked = scope:lower(payment, "payment")
```

The returned function assigns an output path and its descendants to this application under a named role. A more specific assignment can own a nested path. A duplicate site, unknown parent, conflicting output assignment or invalid literal fails setup. Nested applications supply `parent` and `role` alongside `values`. Each definition can declare integer, boolean and string literals. A field explicitly permitted in `expressions` can describe an expression by operation instead. Native admission checks the executable expression.

Inspect `S.describe(session, owner).applications[site]` for the definition ID, local site, parent, role and values. Each owned link carries `details.application` and `details.role` in both directions. Follow the pair of owner and site within a compatible catalog. Keep a stable key or migrate when a structural edit changes that pair. See the [independent transfer example](../tests/features/authoring/composition/contract_applications.lua).

### Read an argument from the enclosing application

The charge above takes its amount from the `shipping` application. Reuse the payment expression under another application of `Fee` and the new owner supplies its own amount. A reference to a same-named foreign definition fails. Integer and boolean slots support executable reads. The existing `expressions` contract controls whether a slot may contain a calculation. String literals remain descriptive.

Inspect `applications.shipping.reads.amount` on the owner. Each path identifies a place that consumed the argument. A direct call may apply a live adjustment around the bound operand. Replacing that operand with the number 3 loses the binding and fails linking even if the arithmetic would agree. [Two transfers](../tests/features/authoring/composition/contract_execution_fidelity.lua) exercise the same action under independent sites. [Nested flags](../tests/features/authoring/inputs/contract_executable_inputs.lua) show the difference between a missing value and false.

For a definition-wide constant use `a.constant(definition, field)`. Scoped linking preserves the declaration handle. Final lowering reads that field again and rejects a conflicting instruction type or value.

### Bind named declaration inputs

When a declaration contains a structured action use, bind the application to its matching contract path. Call `local derive = scope:arguments(site, context)` after binding and before `scope:lower(part, site)`. This opts the application into coverage of the named references already linked under that path. The direct `definition` reference is covered by the application itself.

`derive("requires")` calls the declared executable's builder with the context. `derive("requires.1", adapt)` passes that list entry's nominal handle to the adapter. Both return a Strata instruction tied to the owner's existing use index. Assemble the complete part and lower it once. The check rejects missing references and changes to derived instructions. Use an enclosing expression to extend a predicate.

For scalar slots, `derive("amount")` uses the same application binder as `S.argument`. A checked application that emits instructions must link its integer and boolean values. The compiler uses the original operand read paths to check that an installed instruction actually uses each slot. A setup calculation returning plain data can still read a Lua number.

Publication checks the instructions installed in the book. If a program supplies an alternate compact body, both bodies must retain its named inputs. [The compact test](../tests/features/authoring/composition/contract_application_fields.lua) exercises both history modes and a missing predicate. The setup checks use the existing declaration edges, expansion verification and ordered program capture. They add no journal entries. Public inspection still uses the retained owner, application site and original declaration references.

### Preserve composed outputs

After `scope:arguments(site, context)`, lowering a result through that site makes its returned Strata instructions obligations of the application. For an intermediate builder result, pass the value returned by `scope:outputs(site, part)` to the parent before lowering. This preserves what the child supplied even if the parent builds a different structure.

```lua
local child = scope:outputs(site, {allowed = a.eq(a.actor(), a.ref(1))})
local body = scope:lower({
    a.guard(child.allowed, "wrong actor"),
    a.set(a.actor(), "score", 1),
}, site)
```

Each instruction at the root of a result or inside a record or list gets a local binding to its producer. Expansion verification protects the instruction's operands and nested steps. The same application field checks that follow named inputs through publication now check those bindings in the full and compact programs. The [standalone test](../tests/features/authoring/composition/contract_application_fields.lua) drops the predicate before lowering and the write before publication.

A binding establishes that the specific instruction reached the program. It makes no claim about reachability, execution count or order. Use ordinary Lua data for setup-only metadata. Results that never go through a checked scope do not acquire these obligations.

### Check an expansion before linking it

`local record, check = S.expansions(label, project)` gives a producer two setup functions. Keep `record` private. Call it on the result of the builder. The optional projection selects the data owned by that producer. A detached snapshot preserves nominal references. Call `assert(check(result))` before consuming the result. An unknown result returns false. A changed field raises an error with its path.

Use `S.expansions(label, nil, true)` when a checked value will travel through declaration snapshots. The record belongs to its producer. Detached copies share that original verification result, so mutating a nested value cannot establish a new accepted baseline. This opt-in protects setup data only. See the [snapshot contract](../tests/features/authoring/composition/contract_expansion_snapshots.lua).

For a shallow copy with a different title, pass the same shared object as the second argument to both calls, for example `result.applications`. The projected data must still agree. The [reward test](../tests/features/authoring/composition/contract_expansions.lua) replaces a recipient and operation with same-named handles. Both changes fail. This check detects drift from a builder's output. The builder remains responsible for its own semantics. The setup snapshots never enter the match journal.

## Inspection

For a completed book, admission checks the catalog against the same isolated graph used to reindex later compositions. Both directions of a reference can agree about the wrong application. The authored graph fixes the original positions, contracts, bindings and applications. A generated program may add uses. A direct instruction that cites a use must still identify the original argument path. See [catalog integrity](../tests/features/authoring/catalog/contract_catalog_integrity.lua) and [repeated fact applications](../tests/features/authoring/composition/contract_fact_applications.lua).

Publication includes the instructions of every definition and listener, their signatures, listener order and dispatch routes. Changing a helper, a branch input or a route can change the outcome while leaving the call and its explanation untouched. Strata checks the published programs before play, including the alternate instructions used by compact history.

Use `D.compose(book, fragment)` to add definitions, rules or routes. To extend a published proposal, replace its definition with the result of `D.admit` or `D.intercept` and compose the book again. Composition checks the insertion against its constructor and the source against the previous publication. [Two charges](../tests/features/authoring/composition/contract_execution_fidelity.lua) and [a routed payment](../tests/features/timing/execution/contract_execution_routes.lua) demonstrate both paths.

Keep the finished book together during setup. Copying just its records into a fresh table by value loses their association with the authored graph. A partial vocabulary export has structural checks only. Native save and replay continue to use the admitted catalog.

```lua
local action = S.describe(session, Deliver)
local reads = action.bindings.to.reads
local users = S.usedBy(session, Transfer)
local page = S.usersPage(session, "Operation.TransferCustody", 1)
```

Each row in `action.uses` identifies a dependency and its use site. The reverse index lists each site that refers to the requested symbol. For a reverse result `row`, `S.describe(session, row.id).uses[row.index]` returns the exact forward edge. The index is local to this catalog. Use the owner and application site across compatible builds. Page numbers start at one and each page holds up to 256 entries, with `total` and `pages` for navigation. Returned records are detached copies. Assembling another book from the same graph leaves earlier exports intact. Both `check` and `open` validate the two directions and the application hierarchy when a catalog is present. Read sites describe authored references, so a conditional branch can have a read site even if it never ran.

## What actually ran

A command, procedure or rule referencing a declared operation can be found even outside a card scope. For example, `Command.Send` calls `Action.Deliver`, and `Rule.Reward` observes `Fact.Delivered`. The linker matches direct calls, emissions, named work edits and historical reads to executable declarations. A queue rewrite checks both operation handles and can install the declared replacement from its builder. In the use graph, an unscoped rewrite records its replacement under `rewrite.replacement` or `rewrite_at.replacement`. A scoped rewrite keeps the authored member path. It never infers a relationship from a prefix, comment or label. Computed dispatch and undeclared operations can still lack static links.

```lua
local event = session:events("Delivered")[1]
local trace = S.explain(session, event)
assert(trace.calls[1].symbol == "Fact.Delivered")
assert(trace.calls[2].symbol == Deliver.id)
assert(trace.calls[2].inputs.to == 4)
```

Use this on the trusted host. Named arguments may contain hidden information. The result includes the actual work occurrence, the native context and the parent path from the event up to its chain or interrupt boundary. The `SymbolProgram` records associate compiled program names with declaration IDs. A frame without an indexed declaration has no `symbol`. This path describes executed calls only. Use the work and journal APIs for other events, copies or earlier causes.

A linked `emit` or `publish` exposes the application directly on the retained fact. Members of a simultaneous publication keep their individual sites and share their publication parent. See the [identical facts example](../tests/features/authoring/composition/contract_fact_applications.lua).

For a direct call linked to an application, the retained opening and completion expose `occurrence.application`. Its `owner` identifies the caller's declaration. Its `site`, `definition`, `parent` and `role` identify the application within that declaration. The `argument` field gives the exact call reference path. Follow `trace.operation.application` from a receipt. This requires the corresponding indexed caller and callee and a retained caller opening. An absent link is unknown. Never assign an occurrence by matching argument values or counting previous calls.

For a single journal event use `local inputs, name, symbol = session:inputsAt(event)`. The optional second argument is an expected definition or exact name. A mismatched name fails before any inputs are returned. For an entry already in hand use `session:inputs(row)`. Reading inputs by name keeps inspectors independent of parameter order. Receipt lines also identify their declared payment operation when one was supplied.

Run the [headless example checks](../tests/features/authoring/catalog/symbols.lua) with LuaJIT from the Strata root, passing the shared library path as the first argument.

```sh
luajit tests/features/authoring/catalog/symbols.lua build/settlement/libstrata.dylib
```

## Packet identity

Use the event from the occurrence you care about. A packet identifies a particular execution. Its application identifies the authored use shared by all executions at that site.

```lua
local opening = session:packet_of(event)
if opening ~= 0 then
    local packet = session:occurrence(opening)
    local use = packet.application
    if use then
        local definition = S.describe(session, use.owner).applications[use.site]
        assert(definition.definition == use.definition)
    end
end
```

A linked direct call or fact can supply its own opening. For checked inline statements or several contributions that run together, Strata records one packet opening in the same journal. An iteration or repeated output starts a fresh undertaking. The marker owns contributions without creating a procedure, a local scope, an action or a transaction. A skipped branch has no opening inside it.

Trusted rules use `a.packet_of(event)`. Host inspection exposes the same handle through `session:context(event).packet` and `session:ancestry(event).packet`. Compare handles in the same session history. Zero means no retained packet in scope. For trusted traversal, `session:packet_path(event)` returns retained openings from the direct packet outwards. Copies stop at their own opening. An expired input or parent stops the path and returns `"expired"` as a second result.

Player fields opt in with `:withReceipts{packets=allow}`. Strata calls `allow(opening, actor, session, entry, direct)` for each retained opening. Returning true publishes a scoped occurrence reference, revision and direct membership flag in `row.evidence.packets`. Permission to follow causes is separate.

Use `S.View.packetMembers(surface, state, reference)` for direct rows in the participant's projection. Pass `true` as the fourth argument to include nested rows with a permitted link. A visible outer packet can have an empty direct list. A reference absent from the projection returns `nil, "unavailable"`.

### Opening a request

Use `a.undertake(steps)` in a mutable operation body for one explicit undertaking scoped to those steps. Queries and attached rules cannot open these groups. Each execution has its own opening. A checked use supplies the site when available. Within the steps, `a.packet_anchor()` reads the current packet. `a.anchor()` still identifies the invocation. A loop can run two undertakings in one invocation.

Standard declarations already supply this boundary. See [repeated requests](../tests/features/timing/execution/contract_repeated_declarations.lua). Lookup by the first request must still return the first work item after another request has run. A skipped request leaves surrounding statements alone.

### Deferred execution

A standard declaration uses its request opening. At resolution, cancellation or withdrawal, Strata follows the exact work taken from the queue. A checked queue use keeps its application site. An enqueue with no enclosing use supplies its own opening. A copy opens independently and retains the original as provenance.

| Question about a delivered fact | Trusted lookup |
| --- | --- |
| Which undertaking scheduled it? | `session:packet_of(fact)` unless a nearer application owns the fact |
| Which pending item was consumed? | `session:work_of(fact)` |
| Which chain ran this step? | `session:context(fact).chain` |
| Which commitment and payment belong to that item? | `S.Declaration.inspect(session, actor, "work", work)` |

[Two items from one use](../tests/features/queue/control/contract_queue_packets.lua) share the packet and settle independently. [A declared item and its copy](../tests/features/timing/execution/contract_deferred_packets.lua) settle in either order. A fresh chain resets action scope but can still execute the same work. Reactions and interrupts gain no membership by causation. A handoff changes control without transferring the original packet to the command that issued the handoff.

The compiler groups contiguous checked statement outputs. Separate branches or programs need an explicit relationship to join them. A payment receipt still supplies the relationship between a particular obligation and its debit. See [repeated applications](../tests/features/authoring/actions/contract_packets.lua) and [nested calls](../tests/features/history/causes/contract_packet_membership.lua).

## Declare input and output roles

[The quote example](../tests/features/authoring/actions/contract_declared_roles.lua) uses `P = S.Parameter`. Wrap a scalar checker with `P.role("setup", check)` for a construction value or `P.role("cost", check)` for an executable price. Ordinary executable scalars default to `argument`. A setup value stays on the owner's declaration and cannot be requested as an executable slot. `P.optional` retains role, bounds and default information.

An action family can supply a contract alongside its checks and builder.

```lua
contract = {
    requires = {withinLimit=function(use) return use.fee+(use.extra or 0)<=use.limit end},
    outputs = {affordable="requirement",pay="contribution",paid="result",limit="setup"},
}
```

Named setup checks run in key order against detached, normalized inputs. Derived actions inherit them. Every named output must be returned. A requirement is a guard, a setup output is a scalar, and a contribution or result is an instruction. The role describes the intended use. The normal assembler checks retained instructions and the compiler checks their types where they execute. Price labels alone never spend a resource. A game supplies the debit operation.

Read `tool:describe()` before assembly and `S.Symbols.describe(session,id).contract.interface` for opted-in actions after publication. The interface lists input constraints, output roles and setup check names. The enclosing declaration's `applications[site]` supplies the actual values and read sites. For possible public consequences use `C.describe(book,{semantics=true,occurrences=true})`. For actual consequences use `C.capture` in an ability or `session:outcomes` on the retained completion. A builder's returned expression alone does not prove that an effect occurred.
