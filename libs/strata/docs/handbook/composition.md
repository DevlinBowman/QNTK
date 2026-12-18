# 4. Grow a game without duplicating its rules

[Handbook](README.md) · [Subject index](index.md)

Last Stone fits in a single rulebook module. A larger game may have a move button, a spell that moves a unit and an effect that pushes it. All three change position. Do they all count as a move?

Start by listing what other rules can observe. A trap might trigger when a unit moves voluntarily, but stay quiet when it is pushed. A wall might block both. The answers determine which work is shared.

## Give each decision an owner

| Responsibility | Where to put it | What callers provide |
| --- | --- | --- |
| Choose initial values and variants | Game setup or content declarations | Pile size, take limit, card definitions |
| Accept a player decision | Command | Actor supplied by the host, declared parameters supplied by the proposal |
| Answer a read-only question | Query | The subject and any perspective needed |
| Apply a trusted operation used by several callers | Procedure, or a standard action with named checks | The inputs the operation needs to enforce its contract |
| Announce what happened | Fact emitted by the operation | The participants and result at the time |
| React to a completed occurrence | After rule attached to the fact | The published arguments |
| Offer an author a controlled vocabulary | Exported queries and procedures used by an Ability | The game's approved operations |
| Assemble these pieces | The game builder | Setup, selected rule packages and content |

Use one command while it owns one coherent decision. Last Stone has a single way to take stones. A human and a bot can both submit `Take`. Adding a second kind of host creates no new gameplay operation.

## Keep the whole action and its parts addressable

Suppose Damage causes Life Loss, which changes HP. A rule that watches Damage must distinguish it from paying HP. A rule that watches Life Loss may care about both, depending on the game. Declare the named actions and call the lower operation from each appropriate higher one. A field write alone cannot tell you which rule applied.

Use the [action and chain scopes](../rulebook.md#actions-chains-and-grouped-facts) to identify a particular action and its enclosing package. Carry the precise occurrence forward when a later step needs its result. If two hits must become observable together, group their facts. A chain can contain many actions, several publications and a pause for input. Its identity survives the pause even when the next answer commits in another revision.

When adding an ability, first hold the rulebook fixed and try its published operations. If an operation is missing, try defining it from standard mechanics with Strata fixed. An unfamiliar rule needing a new game definition is ordinary authoring. A rule that loses the acting player or cannot refer back to its own payment exposes a missing guarantee.

## When to share an action

Open [the movement game](../../../../examples/strata/rulebook/game.lua) and [its expansion](../../../../examples/strata/rulebook/expansion.lua). Trace these two paths.

```text
Player chooses Step ──► Step checks the movement budget ──┐
                                                         ├──► Move ──► Relocate ──► Moved
Ability requests Advance ─────────────────────────────────┘
```

`Step` spends the movement budget after a successful move. `Advance` can request that same move without spending the phase's movement budget. Both paths still need to establish who controls the unit, where it may go and whether it can enter the destination.

Here `R` names the [rulebook builders](../../lua/standard/rulebook.lua). The example puts the common requirements on `R.action("Move", ...)`. It generates the `Move` procedure and the `Move.allowed` query. The private `Relocate` helper writes the position. The enclosing action publishes `Moved` with the original and final spots. A push with different authority and consequences could reuse the private position write while declaring its own checks and evidence.

**A useful test for sharing** is to add a new requirement on paper. If “stunned units cannot move” must hold for both callers, change the shared action. If “movement uses one step” only applies to the phase button, keep the charge in `Step`.

## Add a narrow exception

Suppose flying units may enter occupied spots. Copying `Move` into `FlyMove` would create a second place to maintain every requirement. Allowing flight to skip the whole action would also bypass control and distance checks.

The example makes just the occupancy question replaceable. The `EnterSpot` permission can be satisfied by clear space, flight, or another declared grant. Movement still checks the rest. To see a limited exception that expires, read [Passage](../../../../examples/strata/rulebook/passage.lua) and its [tests](../../tests/features/intervention/permissions/passage.lua).

Write the negative case beside every exception. A flying unit may enter an occupied adjacent spot. It still cannot jump two spots or move an opponent's piece. Where two grants could both apply, specify which wins and which gets spent. [Permission ordering](../rulebook.md#add-a-permission-without-changing-move) explains the built-in priority and reservation rules.

## Decide what content may do

Treat a public operation as a promise to other authors. If a spell may move a unit, give the spell `Move`. Keep the raw position writer private. Ask whether every possible caller could safely supply every argument. The operation must check its own authority.

The examples use `D` for the [definition builders](../../lua/standard/definition.lua) and `C` for [content authoring](../../lua/standard/content.lua).

- `D.export` makes a trusted query or procedure available to compiled Abilities. `R.action` exports its action and eligibility query by default. Set `public=false` when they should stay internal.
- `C.interface(book)` builds named calls from the exported signatures. Content can request `api.Move{unit=unit, to=destination}`.
- `C.install` adds Ability declarations. Opening the game checks their compiled instructions and calls. The host must still trust Lua code it loads at setup.
- An export grants a content capability. Player visibility is independently controlled by the [player surface](players.md).

Try [writing an Ability](../rulebook.md#write-an-ability-against-the-published-operations) once the move contract is clear.

## Write an ability that uses an earlier event

Suppose you want a unit to follow an enemy to a spot it entered earlier. Decide which parts of the instruction refer to the past and which are checked now. In this exercise, the destination comes from the earlier event. The other unit must still be an enemy, and the follower must be able to enter that spot now.

Save the next three blocks together as `follow.lua` in the Strata directory. Use the [sample board](../../../../examples/strata/rulebook/game.lua) so you can concentrate on the new ability.

### Select the operations the ability needs

We’ll use three of the operations the board exports. `Enemy` tests the current relation. `Destination` reads the destination recorded in a particular `Moved` fact. `Move` applies the game’s movement rules.

```lua
-- Author a response using a past destination and the current movement rules.
local S = require("lua.strata")
local D = require("lua.standard.definition")
local C = require("lua.standard.content")
local a = require("lua.author")
local game = dofile("../../examples/strata/rulebook/game.lua")
game.entities[4].location = 7
local api = C.interface(game)

local follow = D.ability("Follow", "unit:ref prior:event rival:ref", {
    a.guard(api.Enemy{origin=a.controller(), subject=a.arg("rival")},
            "expected enemy"),
}, "event", api.Move{
    unit=a.arg("unit"), to=api.Destination{move=a.arg("prior")},
})
```

The ability accepts an event reference. It never needs to search for the most recent movement, which could belong to a different unit. The author of `Move` already decided how to check control, adjacency and occupancy.

### Bind the command to the recorded participants

For this exercise, unit 4 is the follower. The trusted command reads the rival from the earlier fact. Supplying a different rival would let a caller use one unit to pass the enemy check and a different unit’s history to pick the destination.

```lua
local prior = a.arg("prior")
local respond = D.command("Respond", "prior:event", {}, "event",
    a.invoke("Follow", a.ref(4), prior, a.event_arg("Moved", prior, "unit")))
local book = D.compose(C.install(game, {follow}), {definitions={respond}})
```

This command accepts any matching movement event on the branch. If your rule says “immediately after” or “once per turn,” the command also needs a timing or usage check. The event identifies what happened. Your game decides when it may be used.

### Test a refusal and an exception

Unit 3 starts at spot 5. Its controller spends a step to enter spot 6. Unit 4 is now adjacent to spot 6, which is occupied. Run the same sequence twice with one difference in the setup.

```lua
local function attempt(flying)
    book.entities[4].flight = flying
    local s = S.open(arg[1], book)
    local first = assert(s:submit(1, "Step", {3, 6}))
    assert(s:query(2, "Destination", {first}) == 6)
    local before = s:save()
    local second, reason = s:submit(2, "Respond", {first})
    if flying then
        assert(second and second ~= first)
        assert(s:get(4, "location") == 6 and s:get(2, "spent") == 0)
        assert(#s:events("Moved") == 2)
    else
        assert(second == nil and reason == "Move.check.occupancy")
        assert(s:save() == before and #s:events("Moved") == 1)
    end
end
attempt(false)
attempt(true)
print("Checked both responses.")
```

Run `luajit follow.lua build/libstrata.dylib` on macOS or use `build/libstrata.so` on Linux. Expect `Checked both responses.`

The ability contains no special case for flight. Both attempts reach the same occupancy check. The rulebook grants the second unit permission only in the second match. The action produces a new `Moved` event and the original event remains available.

Strata recorded the field changes and the history of each accepted input. On refusal it restored the state of the match before `Respond`.

The rulebook gave those changes meaning by publishing `Moved` with its participants and destination. The host retained the returned reference. If your own rule needs the original price, owner or target, decide which operation should publish that value and who will retain the reference.

## Organize files around decisions

Split a module when a reader has to understand unrelated decisions to change one rule. A possible layout for a board game is shown below. Keep only the parts your game needs.

```text
game.lua             assembles the selected packages
setup.lua            defines starting pieces and tuning values
rules/movement.lua   owns entry requirements, movement and its facts
rules/turns.lua      owns the phase sequence and the movement budget
content/spells.lua   builds abilities against the supplied interface
host/play.lua        opens the game and accepts player inputs
```

The builder can compose fragments with `D.compose(setup, ...)`. Pass exported calls into the content builder. Let the turn rules invoke a named move and let reactions observe its facts. This keeps movement independent of particular spells, host code and presentation.

**Your turn.** Find two paths in your game that write the same field. List which checks, costs and facts they share. Keep differences that another rule or player can actually observe. Give each shared decision one owner.

---

← [Compose a recurring turn](loops.md) · [Handbook](README.md) · [Handle time and failure](timing.md) →
