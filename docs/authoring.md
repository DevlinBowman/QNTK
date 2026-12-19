# Author a piece

[Quickstart](quickstart.md) · [Pieces](../examples/chess/data/pieces.lua) · [Chess vocabulary](../examples/chess/chess.lua) · [Benchmark](chess-benchmark.md)

Start with the pawn in the [piece declarations](../examples/chess/data/pieces.lua). Remove the second `Advance` and both sides lose the initial double step. The one-step move, attacks and captures remain. To change promotion, edit only `choices`. The order controls presentation and initial focus. The same set controls admission, including when the codes have gaps.

Try rule edits with a fresh test match. Strata checks the compiled rulebook when it restores a checkpoint. An intentional rule change can require a different save or a migration. The [variant test](../tools/audits/pawn.lua) uses an isolated in-memory store.

## Use Strata on its own

Use `local S = require("qntk").Std` in QNTK or `local S = require("lua.standard")` with Strata on the Lua path. Browse the [standard library by purpose](../libs/strata/docs/standard-calls.md). A scoped name such as `S.Space.Move` and its short form `S.Move` point to the same implementation. The [occupied grid example](../libs/strata/tests/features/space/grid/contract_direct.lua) moves a member by coordinates. Chess uses `S.Grid` with mobile units. `S.Move` relocates a unit and `S.LeaveGrid` removes a captured member. The QNTK names below refer directly to `S.Action`, `S.Rule`, `S.Concept`, `S.Parameter`, `S.Options`, `S.MatchGrid`, `S.Offset` and `S.Offsets`. The [chess rules](../examples/chess/chess.lua) and [Damage and Shield example](../libs/strata/tests/features/intervention/proposals/contract_damage_shield.lua) use Strata directly.

A failed `:compose` undoes the whole ordered group in its catalog, including earlier uses in that call. Correct the cause and retry with the same scope. Builders own any changes they make to external tables or other application state.

Read `S.Symbols.describe(session, action.symbol).contract.literalConstraints` for the integer ranges and scalar alternatives used by the binder. These records participate in checkpoint identity. Games with previously saved typed actions should version their rulebooks. [Chess](../examples/chess/game.lua) uses a fresh slot for its example.

## Declare what a move causes

A pawn's `Move.Attack` describes which destination it can choose. [Chess.Capture](../examples/chess/rules/capture.lua) describes what happens when **any** piece displaces an occupant. The transfer takes the destination as its displaced square unless the selected step supplies another square, as en passant does.

Here is a smaller version for a game that records just the occupant and square. It assumes the game has declared a Transfer operation with a `square` argument and a board field called `unit`.

```lua
local a = require("lua.author")
local square = a.arg("square")
local occupant = a.get(square,"unit")
local Capture = Q.Rule "Capture" {
    on = Transfer,
    when = a.lt(0,occupant),
    publish = "Captured",
    fields = {square=square, victim=occupant},
}
```

Include `Capture` in the catalog's `rules` list. Strata derives the two field types and reads the occupant before Transfer changes it. Other rules can observe `Capture.publish` directly, as the [clock](../examples/chess/rules/clock.lua) does. Use `session:events(Capture.publish.name)` to find committed captures. A rejected move leaves no capture. See the [supported inputs and timing](../libs/strata/docs/symbols.md#conditional-facts).

## Use offsets directly

An offset is a signed pair `{dx, dy}`. It has no implicit facing. Use the pair directly or construct one with `Q.Offset(dx, dy)`. Use `Q.Parameter.offset` to accept a pair as an action parameter. A named set keeps the authored order and rejects duplicates.

```lua
local Q = require("qntk")
local jumps = Q.Offsets "Jumps" {{-2, 1}, {1, 2}, {2, -1}}
assert(jumps.offsets[1][1] == -2)
```

Pass `jumps.offsets` directly to a [Strata pattern catalog](../libs/strata/docs/targets.md). The rule using the offsets chooses its coordinate frame. In chess, `Move.Advance {offset={0,2}}` gives the displacement in one value. The pawn's `relative = true` rotates each pair for Black. The [offset test](../tests/integration/offsets.lua) uses one asymmetric pattern in both frames.

A chess `Move.Advance {offset={-1,3}}` lands on an empty square one file left and three ranks forward in its coordinate frame. Either sign is allowed on either axis. A stationary displacement or one outside the board fails during assembly. `Std.Space.CanAdvance(grid, offset, options)` matches the displacement and checks the destination and intervening grid points against the board's blocker predicate. For example, `{2,2}` checks `{1,1}`. Use `jump=true` to skip intermediate cells while keeping the destination check. Granting en passant still requires the forward double step.

## Declare a grid once

A [warehouse](../tests/integration/transfer.lua) can use the same machinery as a [chessboard](../examples/chess/chess.lua). The game defines the coordinate fields, the valid span of each axis and what blocks a line.

```lua
local Q = require("qntk")
local a = require("lua.author")
local crate, bay = a.arg("crate"), a.arg("bay")
local grid = Q.Grid {
    source=crate, target=bay, x="column", y="level", width=4, height=2,
    blocked=function(site) return a.eq(a.get(site,"column"),2) end,
}
local rail = grid:lines("Rail", {{"level","column"}})
local Tool = Q.Concept "Tool" {reach=grid.patterns}
local loader = Tool "Loader" {reach=Q.Offsets "Arm" {{2,1},{-2,1},{2,-1},{-2,-1}}}
local trolley = Tool "Trolley" {reach=rail}
local tools = Tool:catalog {[1]=loader, [2]=trolley}
local reach = grid:match {
    items=tools.items(), field="reach", selector=a.get(crate,"tool"),
}
```

Use `reach` as a Strata expression. A rail shares a level and checks blockers strictly between the two columns. Supply more pairs to allow additional lines. The game decides whether endpoints may coincide or be occupied. The grid assumes both positions are inside the declared spans. Use `grid.offsets` for one bounded offset pattern and `grid.patterns` for a pattern or ordered list including lines registered here.

For a half turn, supply `halfTurn(amount, item)` to `grid:match`. Return the amount or its negation, applying the same sign to both axes. Symmetric sets can skip rotation. [Chess](../examples/chess/rules/threats.lua) lets the occupying side determine the sign only for relative patterns.

Assign dense codes starting at one. Keep them stable when saves depend on them. `tools.code(loader)` returns 1 and `tools.items()[1]` returns the same definition. A lookalike with the same name cannot stand in for the registered definition.

Use `local rates = Q.Options {7, 0, 3}` for ordered integer alternatives. `rates:values()` gives a detached list, `rates:contains(3)` checks a local value and `rates:test(a.arg("rate"))` builds a Strata predicate. The gap at 2 stays illegal. Pass an encoder such as `tools.code` as a second argument to `Q.Options(items, encode)` to use named declarations.

## Make a reusable tool

This complete example runs with LuaJIT from the QNTK root. Each step uses the same definition with a different offset.

```lua
local Q = require("qntk")
local P = Q.Parameter

local Move = Q.Action "Move" {}
local Advance = Move:define "Advance" {
    offset = P.offset,
    build = function(use, origin)
        return {origin[1] + use.offset[1], origin[2] + use.offset[2]}
    end,
}

local Piece = Q.Concept "Piece" {
    movement = P.many(Move.check),
}

local Scout = Piece "Scout" {
    movement = {Advance {offset={0,1}}, Advance {offset={-2,1}}},
}

local cells = Move:compose(Scout, "movement", {3,4})
assert(cells[2][1] == 1 and cells[2][2] == 5)
```

A builder runs during setup. The example applies offsets to a fixed origin. [Chess's Advance](../examples/chess/rules/advance.lua) builds Strata expressions that read the live board during queries and execution. The game assembles those parts into a transaction and supplies the final king-safety guard.

| Tool | Contract |
| --- | --- |
| `Q.Concept "Piece" { ... }` | Define a constructor for named Strata concepts. Each field takes a check function. A named definition snapshots its data and retains nominal references. |
| `Q.Action "Move" { ... }` | Define a family of action uses. Calling the constructor checks arguments and returns a use with a `definition` reference. |
| `Move:define "Advance" { ... }` | Inherit the parent's parameters, add new ones and optionally supply a setup builder. A child can replace the inherited builder. |
| `Move.check` | Accept a use of this family or a specialization. A same-named definition from another family fails. Concept constructors expose the corresponding check for named definitions. |
| `Move:compose(owner, role, context [, scope [, assemble]])` | Build the ordered uses in `owner[role]` and lower results through a Strata scope. Pass a shared `graph:scope(owner)` to retain application sites for inspection. A scope belongs to one owner. |
| `P.integer(min, max)` | Require a whole number in the inclusive range. |
| `P.oneOf { ... }` | Accept a listed value. Declaration handles compare by identity. |
| `P.optional(check [, default])` | Allow omission. A default passes through the same check. |
| `P.many(check)` | Check a dense ordered list and preserve repeated uses. |

A custom check takes `(value, path)`, returns the accepted value and raises an error for invalid input. Keep checks deterministic. A constructor normalizes a value once. Strata checks the resulting use against its original expansion, including when copied out of a concept. To change a use, construct a fresh one. The optional `assemble(part, use, derive)` step wraps a builder result before lowering so a parent can add consequences at that same application site. An action builder receives `(use, context, derive)` and returns data or expressions for Strata to lower. The [authoring tests](../tests/integration/authoring.lua) demonstrate inspection of two applications.

## Keep every executable contribution

Return one result. A record or list can contain as many instructions as the action needs. Strata passes those instructions through Strata's checked application scope. You can give a parent the following result and assemble it without declaring the outputs again.

```lua
local function build(_, context)
    return {
        checks = {a.guard(context.allowed, "not permitted")},
        update = a.set(a.actor(), "score", 7),
    }
end

local function assemble(part)
    return {part.checks[1], a.when(true, {part.update})}
end
```

Returning only `part.update` fails at assembly and identifies `output.checks.1`. Keeping both and then installing only the update fails at publication. Each returned position has its own identity, even when two guards are equal. Reuse the supplied instructions and wrap them to add conditions. A newly constructed lookalike cannot stand in for the original. Return several contributions in one table because extra Lua return values are rejected.

This checks presence in the installed program. The game still determines when a guard applies, how often an effect runs and which order matters. Keep rule-significant predicates and effects as Strata expressions or steps. Raw Lua numbers, booleans and strings can be setup data. Strata cannot infer their intended role from a field name. Validate game-specific fields at the consuming boundary. See [the repeated guard and compact body tests](../tests/integration/outputs.lua).

## Inspect an input before building

Use `Chess.Move.Advance:describe().inputs` in the chess project. Its `offset` entry requires a pair of integers. Its `requires.choices[1]` is the original condition declaration. Changing this returned description cannot edit the constructor. `Chess.Piece:describe().inputs.relative.default` is false. `Q.Parameter.describe(check)` exposes the same information for a single validator. A custom check with no declared metadata reports `kind="custom"`. The description does not predict arbitrary Lua results or live legality.

## Keep the argument attached to its use

A `P.integer` or a homogeneous `P.oneOf` of signed 32-bit integers or booleans supplies a Strata literal slot on the action. The slot may be absent for an optional field without a default. A supplied value creates the same read obligation as a required argument, including zero and false. For a builder that returns only setup data, read `use.amount` directly. For executable output use `derive("amount")` or equivalently `Symbols.argument(use.definition, "amount")`. Each declared integer slot must reach an installed instruction through its bound operand. Copying the number into a call loses that link, even if its numeric value is unchanged.

For example, a declared charge of 7 with a reduction of 4 can emit `a.invoke(Charge, a.sub(derive("amount"), 4))`. The declared amount remains 7 and the charged amount is 3. A hard-coded 3 or a bound read left in an unused part fails. This tightens the contract for existing executable builders that passed bare numbers from a use.

Use a shared `graph:scope(owner)`, designate that owner on the enclosing program and finish with `graph:compile(book)`. The [execution test](../tests/integration/applications.lua) skips the first of two identical uses and follows the second through restore and replay.

A custom check may convert data into another unit. It does not establish an integer contract automatically. The owner retains optional values and structured parameters. Plain Lua arithmetic and custom data still require tests for how the builder uses them.

## Find the use that failed

Give Strata a function that builds the complete book. This puts declaration loading, composition and compilation inside the same check. If a Lua module builds rules as it loads, require it inside the function.

```lua
local valid, issues = Q.strata.check(library, function()
    return require("game").rules(initial)
end)
for _, issue in ipairs(issues) do
    print(issue.code, issue.message)
    local use = issue.application
    if use then print(issue.phase, use.owner, use.site, use.definition) end
    if issue.conflict then print("Already claimed by", issue.conflict.site) end
end
```

For two identical Carry uses, `Concept.Delivery.steps.2.amount (Action.Carry) [lower] unconsumed application argument` points to the second authored use even when its program runs first. Use the structured fields to navigate. The [diagnostic test](../tests/integration/diagnostics.lua) shows how to compare a report with an occurrence after fixing the rule. See [Strata verification](../libs/strata/docs/lua.md#check-a-rulebook-or-ability-package) for the report contract.

## Bind a named input to an instruction

A named reference inside a composed action already has a position in the owner's Strata catalog. Strata checks every such reference in the use, including inherited fields and individual list entries. An omitted optional field contributes no reference. The action definition itself already has an application binding.

For example, [chess](../examples/chess/chess.lua) defines a condition with an instruction builder. The [advance rule](../examples/chess/rules/advance.lua) combines the resulting predicate with its own rank test.

```lua
local OnStartingRank = Symbols.executable("Condition","OnStartingRank",{
    build=function(_,ctx) return a.eq(ctx.rank,a.add(ctx.home,ctx.forward)) end,
})

-- Inside build(use, context, derive)
if use.requires then
    allowed = a.both(derive("requires"), allowed)
end
```

`derive("requires")` resolves this use's actual declaration and calls its builder with the composition context. To adapt a declaration to a different role, pass a function that receives the declaration and returns a Strata expression or step. For a list, use `derive("requires."..i, adapt)` for each position. The enclosing assembler gets the same function. Chess [binds the capture pattern](../examples/chess/rules/steps.lua) when it builds the common attack test.

Keep the returned instruction in the result. Wrapping it in a larger expression is supported. Reading the field, mutating a derived guard, dropping a returned part or substituting another site's guard can fail during composition or book compilation. A complete check requires publishing the assembled programs with their graph. See [repeated restrictions](../tests/integration/restrictions.lua) and [Strata's contract](../libs/strata/docs/symbols.md#bind-named-declaration-inputs).

A link establishes which instruction came from the field. The game still owns the semantics of the chosen instruction and the branches where it runs. Test both allowed and refused cases.

## Bind a player's integer choice

```lua
local P = require("qntk").Parameter
local a = require("lua.author")
local choice = P.inputs {x=P.integer(0,5)}
local x = choice.byName.x
local base = a.add(3,x)
```

Pass `choice.params` and `choice.requires` to `S.Declaration.define`, use `base` in one `S.Payment.Resource` and forward `choice.values` as the work arguments. Reuse `choice.params` on the resolver. Inputs are ordered by name. Named submissions can use `{x=2}`. The [queued example](../tests/integration/inputs.lua) applies a discount and checks the original choice after restore. This helper generates the standard signature, predicates and argument reads. It supplies no UI or additional named-cost syntax.

## Share the public move

For an action with [declared finite inputs](../libs/strata/docs/standard.md#declare-finite-inputs), pass the Action handle to `S.Route`. The [Chess2 route](../examples/chess2/route.lua) names the public fields and `Move:candidates(session)` reads the input domains. The [warehouse](../tests/integration/transfer.lua) applies the same restrictions to direct commands, including service zero. The string form below keeps explicit discovery for existing games.

A [route declaration](../examples/chess/rules/route.lua) identifies the command inputs the player may see. Chess uses public square labels. The game can declare the route with `S.Route` using Strata alone. `Q.bindRoute(route)` adds `:selection(controls)` and `:input(controls, options)` for Forma. `Q.Route` combines declaration and binding, and `Q.View` exposes `S.View` directly.

```lua
local Move = Q.Route "Move" {
    source = {input="source", as="from"},
    target = {input="target", as="to"},
    choice = "promotion",
}
```

On the trusted host, `Move:offer {source=15, target=31, promotion=0}` creates a complete candidate. Unlisted inputs stay in the command arguments. For viewer-scoped entities mark the mapping with `reference=true` so Strata translates it. `Move:project(inputs)` only selects and renames fields on the host. It cannot grant visibility or translate private identities by itself.

On the screen, `Move:selection(controls)` indexes rows with this command name. After selecting an ambiguous destination, `selection.order` holds the issued keys in presentation order and `selection.choices[key]` retains the original row. A single legal continuation is direct. A custom route label or different interaction can use [the lower-level selection API](input.md).

For dependent targets, call `controls:choices(row)` on an expandable row. Traverse the returned `branch.routes` in the same decision. Pass the exact chosen leaf to `controls:preview(leaf)` or `controls:play(leaf)`. The [courier test](../tests/integration/authoring.lua) follows a parcel to a depot and checks recovery. Branches can contain attempts that fail later guards. Chess uses complete command probes for mobility, mate and stalemate.

## Connect queries, history and input

For a flat command, [the surface](../examples/chess/surface.lua) supplies the source policy, a Strata list query for each source and the optional choice policy.

```lua
local candidates = Move:candidates(session, {
    sources=function(s, actor, view)
        if actor~=view.turn then return {} end
        return s:find("side", actor)
    end,
    targets="Destinations",
    choices=function(s, _, from, to, view)
        return Promotion.options(math.abs(view.board[from]), s:get(to,"rank"))
    end,
})
```

Set `surface.candidates` to that function with `disclosure="legal"`. Omit `choices` for a two-input route. Strata probes every complete command, including late guards. Keep using `:offer` for extra host arguments.

Add `Move:history("moves", "Moved")` to `surface.fields` for matching event inputs. The public mapping and reference translation apply to each row. Only add public data in the optional third argument `function(row, entry)`. Custom fields require their own disclosure policy. For public IDs, `Q.View.incoming(session, actor, query, groups)` indexes true source-target pairs by target. Each group supplies `sources` and `targets`. The game chooses both lists.

[Chess input](../examples/chess/ui/input.lua) uses `Move:input(controls, options)` as the layout's input object. It exposes the same selection as `input.selection`. Keys default to the issued IDs. Use `value(key, choices)` to decode UI keys and `choiceKey(id)` to address an alternative. The binding handles grab, drop, modal focus, preview and invalidation on decision changes. Supply `home(controls)`, `index(controls, selection)`, `focus(guide, id, selected)` and `preview(result)` for game-specific display. Set `undo` and `restart` to control keys to enable those actions. Restart requires confirmation. Return true from `control(input, key)` for any other handled button.

## Current boundary

The chess example assigns each initial occupant a match-local unit number. Castling and promotion preserve it. Each [movement procedure](../examples/chess/rules/alternatives.lua) publishes a scoped step. The `Moved` fact retains that event reference. Other games define their own instance lifetimes.

### Two ways to reach one square

Only declared abilities can authorize a move. Travel enters an empty square. Attack threatens its pattern and can displace an enemy there. No match makes the destination unavailable. Two matching automatic alternatives are a conflict. The diagnostic names the owner and both uses. Refine the conditions if the overlap is accidental. When a player should decide which matching use runs, set `chooseMovement = true` on that piece. The [rook fixture](../tests/integration/movers.lua) adds these fields to its standard declaration before the catalog is built.

```lua
spec.relative = true
spec.chooseMovement = true
spec.movement = {
    Chess.Move.Travel {pattern=Chess.grid.orthogonal},
    Chess.Move.Advance {
        offset = {0,2},
        jump = true,
        requires = Chess.OnStartingRank,
        grants = Chess.EnPassantVulnerability,
    },
    Chess.Move.Attack {pattern=Chess.grid.orthogonal},
}
```

Travel follows clear orthogonal lines. The advance explicitly allows a jump. Only the advance offers the reply. [The move choice](../examples/chess/rules/choice.lua) uses the list position as the option. Strata checks each proposal and records the actual application. Reordering a list can change the meaning of saved inputs. Give rule variants their own save format.

Standard chess keeps the three inputs `source, target, promotion`. A variant with selectable movement uses `source, target, option, promotion`. Zero means automatic movement or no promotion in the respective slot. [The combined variant](../tests/integration/independent_choices.lua) selects the movement and replacement independently on both sides. Each full proposal passes through the original Move checks. Give older experimental variants with a different command signature their own save format.

Use `choices={"option","promotion"}` on a Strata route for ordered alternatives. Supply selectors keyed by the public names. Each receives the session, actor, source, target, view and preceding argument list. The compact Forma picker skips a stage with only one continuation. Explicit paths preserve every selection. [Strata's role guide](../libs/strata/docs/symbols.md#declare-input-and-output-roles) describes the separate construction, application and outcome contracts.

### Attach behavior to the selected move

The chess [Castle builder](../examples/chess/rules/castling.lua) returns an eligibility test and an ordered `steps` list. The selected application alone performs the transfer. A movement result requires `allowed` and may supply `steps`, `grant` and `victim`. Unknown contributions are rejected. The host can supply `game.diagnostic(operation, problem)` to inspect delivery failures, including conflicting rules discovered during handoff. Keep this callback with the trusted game host.
