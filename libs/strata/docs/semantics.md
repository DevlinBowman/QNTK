# Inspect public requirements

[Handbook](handbook/README.md) · [API map](handbook/map.md) · [Publish a game API](rulebook.md) · [Prose](prose.md)

Use the existing Lua authoring catalog at setup. Ordinary `C.describe(book)` keeps its four original fields. Opt in to additional information when a tool needs to understand the public vocabulary.

```lua
local C=require("lua.standard.content")
for _,op in ipairs(C.describe(book,{semantics=true})) do
    if op.name=="Draw" then
        for _,slot in ipairs(op.inputs) do
            print(slot.name,slot.type,table.concat(slot.concepts,", "),slot.minimum)
        end
    end
end
```

The result is a detached description. Mutating a row cannot edit a declaration. Runtime checks and ordinary ability admission still apply. Use this catalog in a trusted authoring tool. Public authoring access does not establish permission to display information to a player.

| Field | Meaning |
| --- | --- |
| `category` | A concept, relation or declared execution scope, when available. |
| `extends`, `from`, `to` | Other public concepts named by the predicate declaration. |
| `inputs` | Ordered parameters. Each has a name, native type and required flag. Every argument is required at the call boundary even when a phrase supplies an implicit value. |
| `inputs[i].concepts` | Public concepts required of that reference. Multiple entries are simultaneous requirements. |
| `inputs[i].relations` | Public relations with an origin parameter when identified. |
| `inputs[i].minimum`, `maximum` | Inclusive bounds recognized from strict integer comparisons against literals. |
| `allowed` | Name of the exported decision query generated for an action, if present. Supply the same arguments and use an authorized session. |
| `mayAmend` | A before rule can change the requested inputs. Apply constraints to effective arguments and defer the decision to the game. |

An operation that includes another operation's admission checks carries their public constraints through the argument mapping. For example, [an attachment using a container](../tests/features/state/attachments/contract_attachment_admission.lua) can pass its host as the owner and its item as the member. A required relation between owner and member then appears on the item with the host as origin. If the game computes the owner from a field, the origin remains unspecified. The eligibility query still checks the actual owner.

The catalog reads `R.action` requirements and simple leading guards on declarations. It stops at the first other instruction. It never follows calls into private implementations or interprets a conditional check as a universal constraint. A missing bound, concept or decision query leaves that information unknown. Named parameters alone carry no game semantics.

[Delivery](../tests/features/authoring/content/semantics.lua) exercises the same declaration with two limits and an amendment. [Prose](prose.md) consumes an unambiguous concept when the game supplies a matching vocabulary. Explicit grammar roles still take precedence. The native ABI, save format and runtime instruction set are unchanged.

Only a public Action can supply an action capture or measurement. Its eligibility query and private checks share its declaration for attribution. Passing either helper to `C.capture` or `C.measure` fails during installation. [The action identity example](../tests/features/authoring/actions/contract_action_identity.lua) includes a redirected amount and its resulting receipt.

## Discover evidence from an occurrence

Use `C.describe(book,{semantics=true,occurrences=true})` to include published facts alongside public operations. A row with `kind="fact"` describes evidence. It has `fields` in declaration order and no callable signature. The ordinary catalog and `C.interface(book)` still expose only callable operations.

The game opts in by annotating a fact at setup. For example, a delivery game can record both the order and the shipment, then carry only the shipped quantity forward.

```lua
local D=require("lua.standard.definition")
local event=D.context(D.fact("Delivery","shipped:int ordered:int internal:int"),{
    shipped={role="quantity",admission="stock",resolution="credit"},
    ordered={role="quantity"},
})
```

Install the returned fact in the game's definitions. Each published field derives its type from the fact signature. Its `bindings` map identifies the argument available at each stage. Capture uses the field's own name. Later stages require an explicit argument from the game's existing route. The declaration describes that route and does not create it. The game must actually pass the value into the declared argument. Unlisted fields stay private.

In the [delivery test](../tests/features/authoring/content/context.lua), either quantity could supply a number at capture. At resolution only `Delivery.shipped` is available. The reader binds that field to `credit`. For example, `reader:evidence("Delivery","resolution",reader.actions.Reward.inputs.points,"quantity")` returns an ordinary argument expression and a description. Missing or competing candidates return `nil, reason`. The type and requested role must agree. A required reference concept needs an exact match. The game retains authority over live relationship and permission checks.

The standalone Quali book publishes four health occurrences using its existing trigger declarations. `HPLoss` and `HPGain` supply `amount`. `DamageApplied` and `HealApplied` supply `applied`, the actual HP change. All four carry the selected quantity into the reaction's `amount` argument. The subject is available at capture only. Publication never implies a permanent survived treatment or a player may inspect internal history.

### Read the event that caused a reaction

If the rulebook passes an event position as an argument, use the same public field reader that captured outcomes use. For example, a reaction receiving the Delivery above can read the shipped amount without executing another delivery.

```lua
local shipment = C.occurrence("Delivery", a.arg("cause"))
local shipped = shipment:field("shipped")
```

Use `shipment:role("subject")` when the fact declares one unambiguous subject. A missing, private or ambiguous field fails compilation. A supplied position of the wrong event type fails at execution. A reference identifies the recorded subject. Its current membership and eligibility still require live checks. See the [outcome tests](../tests/features/outcomes/discovery/outcomes.lua).

## Discover consequences of an action

An author declares what an action does. The operation body and attached rules supply the possible consequences. Use the question that fits the stage of authoring.

| Question | Read |
| --- | --- |
| What can the draft publish? | `C.describe(book, {occurrences = true})` includes a sorted `produces` list for each public procedure. Drafts can contain unresolved references. |
| What can the installed definition publish? | `session:produces("Survey")` reads the frozen catalog, including the selected compact implementation. |
| What did this invocation publish? | `session:outcomes(completion, "Mapped")` returns the retained occurrences earned by this completed action. |

In the [survey example](../tests/features/outcomes/discovery/contract_compiled_consequences.lua), a fixed route selects the surface sensor. Its helper publishes a private signal whose reaction produces a public observation. The survey can produce `Located` and `Mapped`. A sensor selected during play also admits `Sounded` as a possibility. A particular survey can produce none of these.

Discovery follows inline helpers, their reactions and reactions to facts. It stops at nested actions and chains. Trial calls roll back. Scheduling work grants no claim to its later results. The root's own after rules run beyond its completion. Only facts with public `D.context` fields appear in the Lua list.

A draft preview runs without a native library. When checking or opening a game, Strata verifies generated measurements and captured selections against the final compiled paths. Editing the route after installing a reader can produce `compile.unavailable_consequence`. The diagnostic identifies the action, requested fact and generated reader.

For example, Damage may publish both DamageApplied and HPLoss. Heal may publish HealApplied and HPGain. The [shipping test](../tests/features/outcomes/discovery/consequences.lua) changes a helper's publication and checks that both the reader and installation stop accepting the old result. There is no second list of outcomes to synchronize.

Use `reader:measurement("Damage","HPLoss","target")` to preview this selection. It identifies `amount` as the quantity and the fact's `target` as the subject to compare with the requested input. An impossible or ambiguous selection returns `nil, reason`. This preview requires no active match.

### Use a result in another step

In an Ability installed through `C.install`, `C.measure(call, event, subject)` runs one public action and sums one unambiguous public integer quantity. Pass a reference parameter name to count only facts about that requested participant. Omit it for the total across subjects. No matches give zero. The normal return of the action is discarded. For instance, three damage against a unit with two HP can return three and produce a loss of two.

The [installer](../lua/standard/outcomes/compilation/compiler.lua) validates the selection against the final book and generates a procedure shared by matching call sites. Capture, measurement and trusted history select contributions through the same [action outcome query](lua.md#inspect-history) on the child completion. A nested action, a previous hit and later queued work cannot contribute. The generated procedure is callable by the installed Ability and omitted from the Lua authoring catalog. Ability code gains no journal primitives.

The [shipment example](../tests/features/outcomes/discovery/consequences.lua) measures the quantity published by one invocation. Bind the result once when several steps need it. Reusing the call expression would run another action.

## Compose collections of outcomes

Use `C.capture(key,call)` when the next step needs individual facts, more than one kind of fact, or both the return value and the consequences. The builder creates ordinary declaration data. Only `hit:run()` executes the action. It binds the completion to a lexical local. Every use of that local refers to the same invocation, even after another call of the same operation. `hit:result()` reads the declared return value and fails installation for void actions.

The public fields, types and possible facts come from the final book. `reader:consequence(name,event)` previews the corresponding fact. It works even when a fact has no numerical quantity. The game defines what each field means. For instance, Quali reads controller at the HP loss observation boundary, before group departures. A departed Summon's owner can now differ from the player receiving the question.

| Authoring expression | Meaning |
| --- | --- |
| `hit:outcomes("HPLoss")` | Keep all contributions, including repeated subjects. Nested actions have their own completions. |
| `{distinct="target"}` or `{distinctRole="subject"}` | Select the first fact for each scalar key in publication order. Later filters apply to those selected facts. This operation does not sum repeated contributions. |
| `loss:role("quantity")` or `loss:field("amount")` | Project a unique public role or a named public argument. Competing roles require an explicit field. |
| `losses:where(key,predicate)` | Filter using a read-only expression built from the bound row. |
| `losses:refs(key,selector)` | Project one reference per row for a later list input. Retain order and duplicates. Live eligibility is checked by the receiving operation. |
| `losses:count()` and `losses:each(key,body)` | Count the rows or run a sequence per row. Each sequence may make decisions and capture other actions. |
| `local step,saved=losses:bind("saved")` | Insert `step` in the program before using `saved`. Freeze the selected rows once, including any predicate that reads live state. |

The [shipping example](../tests/features/outcomes/discovery/outcomes.lua) filters deliveries, sends a list of recipients to another operation, distributes payments and uses facts produced by those payments. A saved collection retains event handles. It does not copy entity state or make retired objects live. A new invocation must be captured separately. Queued work that runs after completion is outside the collection.

### Compare results across calls

In [this example](../tests/features/outcomes/grouping/outcome_groups.lua), one shipment and several deliveries refer to the same people. The two operations use different names for the buyer and the quantity. Their public fact roles let the author compare them directly.

```lua
local shipment=C.capture("ship",a.invoke("Ship"))
local arrival=C.capture("deliveries",a.invoke("Receive",a.var("buyer")))
local collect,received=arrival:collect("Received",a.arg("people"),"buyer")
local matched=shipment:outcomes("Shipped"):join(received)
local steps={
    shipment:run(),collect,
    matched:each("person",function(sent,got)
        return {a.invoke("Report",sent.keys[1],sent:sum(),got:sum(),got:count())}
    end),
}
```

`collect` runs the captured call once per input and binds the concatenated evidence. Use this step in place of that call's `run()`. Reusing the returned rows never invokes the operation again. The normal installation checks still resolve the possible facts, exposed fields and types against the book.

Start with `rows:group()` for one source. Chain `:join(other,options)` for more. Each response receives one group per source in declaration order. The first source determines key order and supplies `first`. Each group exposes its `rows`, frozen `keys`, `count()` and `sum()`. The default key is the subject. The default sum reads the public quantity. To use another numeric expression, supply `group:sum(function(row) return row:field("weight") end)`. Two rows on each side contribute twice to their respective totals and generate one response.

| Mode for an added source | Which first-source keys survive |
| --- | --- |
| `intersection` (default) | Keys present in this source |
| `difference` | Keys absent from this source |
| `left` | All remaining keys, with zero count and sum for an absent group |

Pass `by=function(row) return row:role("subject"),row:field("lot") end` for a composite key. Supply `rightBy` when the new source uses another spelling or query. Further joins inherit the first selector unless overridden. All key projections finish before any response. A live property in a selector therefore means its value at grouping time. To compare visits or controllers at an earlier instant, select historical evidence explicitly. [Three-source tests](../tests/features/outcomes/grouping/contract_outcome_sets.lua) cover mixed modes, repeated keys, empty inputs and signed totals.
