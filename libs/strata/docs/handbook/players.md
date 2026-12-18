# 6. Give a player a view and a way to act

[Handbook](README.md) · [Subject index](index.md)

A useful player interface can answer three questions. What can I see? What can I do? How do I send that decision back? The answers may differ for two people looking at the same match.

In Last Stone both players can see the pile and whether the game has ended. Each can ask whether they won. Only the marker holder should see take actions. We can implement that without teaching the client any of the command's guards.

## Project a decision without spending it

For a large set of candidate commands, ask the trusted session for `s:viability(actor,candidates,revision)`. The mask identifies viable routes and separately indexes waiting, invalid and vetoed entries. Ask `s:probe` for the reasons you need. Keep candidates in order and discard a result if the revision changed. Use `s:lookup_stats()` to check actual reuse in your workload.

A query for standing protection can read a single value. A preview that depends on a later choice may need an isolated attempt. Use `s:project_many(viewer,fields)` to read visible fields in a batch and the [viewer](../players.md) to limit disclosure. A failed proposal can contain trusted causes and hidden identities. Expose only feedback the player may see. A preview never acquires permission to commit.

## Describe the public view

Starting here? [Build Strata](README.md#meet-last-stone) and create a folder named `practice` in the Strata directory.

Save the following three blocks together as `practice/view.lua`. They use the included [rulebook](../../../../examples/strata/stones/game.lua). To use your own chapter 3 version, change the import to `practice.game`.

```lua
-- Give two players separate views of a single match and exercise one offered command.
local Session = require("lua.strata")
local bind = require("lua.viewer")
local Player = require("lua.player")
local game = dofile("../../examples/strata/stones/game.lua")
local settings = {pile=5, limit=2}
local s = Session.open(arg[1], game(settings))

local fields = {
    {key="remaining", query="Remaining"},
    {key="finished", query="Finished"},
    {key="won", query="Won"},
}
```

A **surface** is the host's declaration of what may be shown. Here each displayed value comes from an existing scalar query evaluated for the bound player. Publishing a query is a disclosure decision. Review what it can return even when its underlying fields are private.

## Let the command decide legality

```lua
local function candidates()
    local proposals = {}
    for n = 1, settings.limit do
        proposals[n] = {command="Take", args={amount=n}, label="Take " .. n}
    end
    return proposals
end

local surface = {disclosure="legal",fields=fields, preview=fields, candidates=candidates}
local one = bind(s, 1, surface)
local two = bind(s, 2, surface)
local start = assert(Player.read(one))
assert(start.state.view.remaining == 5)
assert(#start.rows == 2 and #Player.read(two).rows == 0)
```

Here `disclosure="legal"` makes availability public. For concealed rules, use [the default offer policy](../players.md#keep-a-prerequisite-private). The generator proposes amounts from the same settings used to build the game. Both players get the same candidates. The viewer probes these commands in isolation and offers the successful ones. The second player has no offers because `Take` enforces the turn rule.

For a large board, begin with the relevant pieces and destinations. Use a query or [expandable route](../players.md#message-reference) to narrow the next decision. Avoid building every combination just to draw the first menu. [Performance guidance](../performance.md#ask-for-the-smallest-useful-answer) explains what a viability mask can tell you.

## Submit a published route

```lua
local offer = start.rows[2]
assert(offer.name == "Take 2")
local forecast = assert(start:preview(offer))
assert(forecast.view.remaining == 3 and Player.read(one).state.view.remaining == 5)

local receipt = assert(start:submit(offer))
assert(start:submit(offer).revision == receipt.revision)
local nextTurn = assert(Player.read(two))
assert(#Player.read(one).rows == 0 and #nextTurn.rows == 2)
print("Player 2 sees " .. nextTurn.state.view.remaining .. " stones.")
```

Run `luajit practice/view.lua build/libstrata.dylib` on macOS or substitute `build/libstrata.so` on Linux. Expect `Player 2 sees 3 stones.`

The example picks the second row to simulate clicking a button. In a client, attach the row to the button you draw. Pass that same row to `start:preview` or `start:submit`. Strata remembers the route, revision and receipt. A retry from the same page returns the original receipt. After a successful command or a stale view, call `Player.read` again to see the current choices.

## Check for accidental disclosure

Imagine a hidden trap under one tile. If a move to that tile disappears from the menu, the player may locate the trap without ever seeing its field. If the design allows a player to attempt the move, decide how the game resolves that attempt and what a preview may reveal.

- Review routes, names, availability, refusal text, counts and previews from each seat. Disable a sensitive route's preview with `preview=false` when appropriate.
- Bind the actor in the trusted host. Keep that endpoint while the session runs. Send detached results to the player. Keep raw history, session handles and [diagnostic evidence](../decisions.md#trusted-diagnostics) private.
- When a prompt asks for an object, return the offered reference with its original type. A fresh binding after restore requires fresh views. See [answering a private prompt](../players.md#preview-an-answer).
- Decide how your application authenticates players, transports messages and recognizes retries across restarts. Endpoint receipts live in memory.

**Your turn.** Make a table with one row per piece of information and one column per audience. Include spectators and previews if you have them. For each hidden value, try to infer it from the available actions.

---

← [Handle time and failure](timing.md) · [Handbook](README.md) · [Test the design](testing.md) →
