# 3. Build a turn from the rules

[Handbook](README.md) · [Subject index](index.md)

This chapter builds [game.lua](../../../../examples/strata/stones/game.lua) and [play.lua](../../../../examples/strata/stones/play.lua). Run the [included game](README.md#meet-last-stone) first, or type along. To keep your work separate, create a folder named `practice` in the Strata directory. Save the first three Lua blocks in order in `practice/game.lua`.

## Name the things that change

```lua
-- Build a two-player rulebook in which the marker determines who moves and who wins.
local a = require("lua.author")
local D = require("lua.standard.definition")

local first, second, tableId = 1, 2, 3
local board = a.ref(tableId)
local remaining = a.get(board, "stones")
local finished = a.eq(remaining, 0)
local holding = a.eq(a.actor(), a.get(board, "marker"))
```

Read `a.get(board, "stones")` as “when this runs, read the current pile.” The `a` functions build **expressions**. At setup, `remaining` is a description of a read. During play the engine evaluates that read against the current session. Two turns can use the same expression and get different answers.

`a.ref(tableId)` identifies the shared board. `a.actor()` means whoever supplied this input. `a.eq` compares the results. Both `finished` and `holding` are expressions that we can reuse in a check or a query.

## Turn the written checks into a command

```lua
local function take(limit)
    local amount = a.arg("amount")
    local left = a.var("left")
    return D.command("Take", "amount:int", {
        a.guard(a.negate(finished), "game over"),
        a.guard(holding, "wrong turn"),
        a.guard(a.lt(0, amount), "take at least one", "amount"),
        a.guard(a.negate(a.lt(limit, amount)), "over limit", "amount"),
        a.guard(a.negate(a.lt(remaining, amount)), "too few stones", "amount"),
        a.let("left", a.sub(remaining, amount)),
        a.set(board, "stones", left),
        a.when(a.lt(0, left), {
            a.set(board, "marker", a.get(a.actor(), "opponent")),
        }),
        a.emit("Taken", a.actor(), amount, left),
    }, "int", left)
end
```

Read the command from the outside in.

1. **Signature.** `"Take", "amount:int"` gives the command a name and one signed integer parameter. `a.arg("amount")` retrieves that parameter. The host supplies the actor separately.
2. **Checks.** `a.guard` refuses the input when its condition is false. The first failure supplies the reason. `a.lt(x, y)` means `x < y`. Negating `limit < amount` expresses `amount <= limit`. Naming `"amount"` on a guard lets a trusted host identify the problem argument.
3. **Calculation.** `a.let` evaluates the subtraction once and stores the result in a local called `left`. `a.var` describes how to read that local. If you evaluated the subtraction again after the write, the reported amount left would be too small.
4. **Changes.** Write the new pile, then use `a.when` to pass the marker only if some stones remain. Ordinary Lua `if` during setup would just test whether the expression table exists.
5. **Evidence and return.** `a.emit` announces a typed fact after both changes. The final `"int", left` makes the new pile size the result the host receives. The last successful take returns zero.

The checks run in the same order as the [written examples](rules.md#play-one-turn-badly). Someone taking three when only one stone remains hears “over limit” first. If that priority matters, include it in your tests.

## Build the rulebook

```lua
local function positiveInteger(n)
    return type(n) == "number" and n >= 1 and n <= 2147483647 and n % 1 == 0
end

return function(settings)
    assert(positiveInteger(settings.pile), "expected a positive pile size")
    assert(positiveInteger(settings.limit), "expected a positive take limit")
    return {
        entities = {
            {id=first, opponent=second},
            {id=second, opponent=first},
            {id=tableId, stones=settings.pile},
        },
        fields = {
            {"stones", "int", 0},
            {"marker", "ref", first},
            {"opponent", "ref", first},
        },
        definitions = {
            D.query("Remaining", "", "int", remaining),
            D.query("Finished", "", "bool", finished),
            D.query("Won", "", "bool", a.both(finished, holding)),
            D.fact("Taken", "player:ref amount:int left:int"),
            take(settings.limit),
        },
    }
end
```

Here ordinary Lua checks settings once. The upper bound is Strata's signed 32-bit integer maximum. A zero limit would leave a fresh game with no legal command, so the builder rejects it before play.

Here `D` is the short name for Strata's [definition builders](../../lua/standard/definition.lua). Each field declaration gives a name, type and default. Entity rows override those defaults. Only the board's `stones` and `marker` and the two players' `opponent` fields matter to this rule. Defining the field does not automatically make its value visible to a player.

The `definitions` list registers three read-only questions, the shape of the `Taken` fact and the command. Its fact parameters match the three values emitted by `Take`, in order. There is no independent victory flag to keep synchronized.

## Adapt the command to your own rule

Take the signature you drafted in [chapter 1](rules.md#draft-a-command-signature). Write its guards in the order you want failures reported. For each accepted input, list the fields it changes and the fact another rule could observe.

A useful check is to read the command with every display and input method hidden. Could a bot submit a value that the interface would never offer? Try it. If it succeeds when it should fail, put the missing check on the operation that owns the rule. If several commands must share that check, [chapter 4](composition.md#when-to-share-an-action) shows how to give them a common action.

## Play the match

Save this last block as `practice/play.lua`. It uses the same host as the included example, with the import pointed at your copy.

```lua
-- Drive one match with ordinary host calls and show how a refused move can be corrected.
local Session = require("lua.strata")
local game = require("practice.game")
local settings = {pile=5, limit=2}
local s = Session.open(assert(arg[1], "supply the Strata library path"), game(settings))

local function play(player, amount)
    local left, reason = s:submit(player, "Take", {amount})
    if left == nil then
        print(("Player %d: %s"):format(player, reason))
    else
        print(("Player %d took %d, %d left"):format(player, amount, left))
    end
    return left
end

assert(play(1, 2) == 3)
assert(play(1, 1) == nil)
assert(play(2, 2) == 1)
assert(play(1, 1) == 0)
assert(s:query(1, "Won", {}) == 1)
print("Player 1 wins.")
```

From the Strata directory run `luajit practice/play.lua build/libstrata.dylib` on macOS or `luajit practice/play.lua build/libstrata.so` on Linux. See [build help](../troubleshooting.md#build-and-loading) if the library cannot be found.

```text
Player 1 took 2, 3 left
Player 1: wrong turn
Player 2 took 2, 1 left
Player 1 took 1, 0 left
Player 1 wins.
```

`Session.open` compiles and checks the definitions. `s:submit` submits a command. A return value of `nil` means it did not commit. A successful command can return `0`. For a boolean query, explicitly compare with `1` because Lua treats zero as true.

The script supplies a sequence of proposals and checks the result. It has no code to switch players or determine victory. A different host can now use exactly the same rulebook.

**Try a change.** Just before the last successful move, insert `assert(play(1, 2) == nil)`. You should see “too few stones” and the same winner. Explain why player 1 gets to act again.

---

← [Model state](state.md) · [Handbook](README.md) · [Compose a recurring turn](loops.md) →
