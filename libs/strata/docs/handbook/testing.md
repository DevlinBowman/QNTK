# 7. Test the design against the rule sheet

[Handbook](README.md) · [Subject index](index.md)

A game can produce a plausible winner while accepting illegal commands along the way. Start with the examples you wrote before coding. For each one, check the decision, the resulting state and the evidence another rule would see.

## Verify the rulebook before play

Suppose an action called `Exhaust` requires its target to be a `Permanent`. Before you test that action on a board, check whether the game defines the term. From the Strata directory, run the [verifier](../../tools/verify.lua) on a trusted Lua rulebook. Add an Ability file to check an expansion against the same game. These commands use the included example and the macOS library name. On Linux use `build/libstrata.so`.

```sh
luajit tools/verify.lua build/libstrata.dylib ../../examples/strata/rulebook/game.lua
luajit tools/verify.lua build/libstrata.dylib \
  ../../examples/strata/rulebook/game.lua ../../examples/strata/rulebook/expansion.lua
```

Your game file can return a composed rulebook or a function that builds one with no arguments. The optional expansion can return one Ability, a list of Abilities, or a function that takes the published game API and returns either form. The tool executes both files as trusted Lua. It exits with 0 on success, 1 on a failed check and 2 for incorrect usage.

If your game omits `Permanent`, a requirement written as `{name="target",concept="Permanent",parameter="unit"}` produces this report.

```text
[compile.unknown_definition] Exhaust / target (instruction 2)
  Permanent is undefined. Exhaust requires it as a concept for parameter 'unit'.
  Define Permanent with R.concept or supply a boolean query accepting subject:ref.
```

Check the spelling and which declarations you composed into the game. If the concept is missing, [define what qualifies](state.md#author-a-concept-and-a-relation) using the game's existing state. If an Ability calls a private procedure, review the [published operations](../rulebook.md#write-an-ability-against-the-published-operations) for one that enforces the intended rule.

A game can start with no Permanents in play. Verification should succeed in that position. Test which subjects qualify before and after a relevant change, then try resolving the Ability after its chosen subject stops qualifying. Those tests establish whether your definition and recovery rule express the intended behavior.

Use [the Lua check functions](../lua.md#check-a-rulebook-or-ability-package) to collect these reports in your own tools.

## Interpret logic warnings

A successful compile tells you Strata can run the declarations. The verifier then looks for places where the declarations may prevent the game from doing what you intended. Warnings leave the exit code at 0.

Consider three versions of the same requirement.

| What the game defines | What the verifier can tell you |
| --- | --- |
| `Exhaust` requires `Permanent`, but the rulebook omits that definition. | Compilation fails. Supply the missing definition. |
| `Permanent` exists, but its predicate returns the literal `false`. | `logic.impossible_requirement` warns that `Exhaust` cannot pass its target check. Look for a placeholder left in the rulebook. |
| `Permanent` reads a field that starts false for every entity. | The initial state alone warrants no warning. Test the action that first changes the field. |

The verifier also recognizes opposing checks on the same boolean argument or field, and simple always-failing Ability guards. A `logic.query_cycle` report prints a path such as `Unit -> Permanent -> Unit` when the queries call one another before reaching a branch or guard. Check which concept should supply the base definition.

For `logic.unreachable_ability`, trace the command or interrupt that should reach the Ability. The expansion example above defines two Abilities for a host to call. Until the host supplies an entry command, both are expected to produce this warning. Run the verifier on the fully assembled game to check the wiring.

A `logic.missing_route_key` warning identifies an unregistered literal dispatch key. For a dynamic key the verifier considers every registered target. If one can enter the queue without a rank in a reachable [resolution policy](../standard.md#resolution-rules), `logic.unranked` names the operation and the rule or program that can schedule it. Check whether that work can still be pending when the policy runs.

The verifier follows possible paths through branches. It cannot establish whether every path is playable or whether every match can finish. Exercise those cases with commands, answers and [progress checks](../decisions.md#progress-evidence).

## Explore reachable positions

Suppose a rule lets a player choose a number from 1 to 2. A later check requires a number greater than 2. Every declaration can compile and the player can still get stuck. Strata can try both answers on separate branches and show the command that led to the prompt. The [regression test](../../tests/features/authoring/analysis/explore.lua) constructs exactly that case.

Supply the part only the game knows. List the actors, the concrete commands worth trying in this position, whether play has finished and any outside ways to continue. Include interrupts and fallback commands. Strata finds pending requests for those actors, tries the offered answers and tries declining when allowed.

Run the [five-stone game](../../tests/support/exploration/game.lua) with its [exploration model](../../tests/support/exploration/model.lua). The model reads the current actor from the marker, proposes taking one or two stones and uses the game's own `Finished` query to recognize an ending. The game checks each proposal.

```sh
luajit tools/verify.lua build/libstrata.dylib tests/support/exploration/game.lua \
  --explore tests/support/exploration/model.lua
```

The model returns a function and search limits. The function receives a read-only branch. This run explores 20 positions and 24 inputs, including different ways to reach the same pile size. It also requires a path to a terminal position from every reachable state.

Only set `complete=true` if the model covers every actor and every way to continue in this position. Omit it when sampling. If a timer can release a wait, count it in `wakeups`. A nonzero count prevents a stall report. To explore an automatic rule driven by a host command, include that command among the candidates.

Omit `key` unless identical keys really do give the same future decisions. For Last Stone the marker matters as well as the pile size. If an earlier event can change what a player may do, include that evidence or keep the paths separate.

For games where every position should have a way to finish, set `requireTerminal=true`. The verifier traces paths back from every ending it found. A cycle with an exit passes. A closed group of positions that can never finish produces `progress.no_terminal_path` and an input path. This test asks whether a finish is possible. Players might still choose to keep playing.

With `--explore`, exit 0 means the supplied model was fully explored without a confirmed failure. Exit 1 identifies a failed check or execution fault. Exit 3 means the search was incomplete, including a bound reached or an external transition the model did not simulate. See [the host API](../decisions.md#exploration-results) for the callback and limits.

## Prove a refusal changes nothing

If you skipped the earlier exercises, [build Strata](README.md#meet-last-stone) and create a folder named `practice` in the Strata directory. Save these two blocks together as `practice/check.lua`. From the Strata directory, run `luajit practice/check.lua build/libstrata.dylib` on macOS or substitute `build/libstrata.so` on Linux. The example uses the included game. Change the import to `practice.game` to test your version.

```lua
-- Check a refusal and a last-stone victory against the same opening position.
local Session = require("lua.strata")
local game = dofile("../../examples/strata/stones/game.lua")
local s = Session.open(arg[1], game{pile=1, limit=2})
local before = s:save()
local checks = s:probe(1, {{command="Take", args={2}}})
assert(checks[1].status == "blocked" and s:save() == before)

local result, why, refusal = s:submit(1, "Take", {2}, checks.revision)
assert(result == nil and why == "too few stones")
assert(refusal.parameter == "amount" and refusal.requested == 2)
assert(s:diagnostic().code == "rule.refused")
assert(s:revision() == 0 and s:save() == before)
assert(#s:events("Taken") == 0)
```

The first check proves the probe left the match alone. The next checks prove the actual submission enforced the rule and explain why. The host can still inspect the report even though the match checkpoint is unchanged.

## Check the final move

```lua
assert(s:submit(1, "Take", {1}) == 0)
assert(s:query(1, "Finished", {}) == 1)
assert(s:query(1, "Won", {}) == 1 and s:query(2, "Won", {}) == 0)
local fact, count = s:latest("Taken")
assert(count == 1)
local taken = fact.inputs
assert(taken.player == 1 and taken.amount == 1 and taken.left == 0)

local final = s:save()
local again, reason = s:submit(1, "Take", {1})
assert(again == nil and reason == "game over")
assert(s:save() == final and s:replay():save() == final)
print("One stone, one winner, one fact.")
```

One turn can produce many journal rows. The test asks for the specific fact the rule promised. Replay then rebuilds the match from accepted inputs. Matching checkpoints establish reproducibility for this run. A consistently wrong rule can also replay perfectly, which is why we checked the winner separately.

## Expand the cases deliberately

The [Last Stone tests](../../tests/features/authoring/analysis/stones.lua) fork a session for each legal amount. A fork is an independent copy of the current match. Sibling branches can now try different commands without undoing one another.

For the five-stone game with a limit of two there are eight complete sequences of legal takes. You can count them on paper. There is one way to finish a pile of one and two ways to finish a pile of two. Each larger pile can begin with either a one or a two, so the next counts are three, five and eight. The tests also play all seven endings for four stones with a limit of three.

For larger games, start with a short set of cases for each decision.

| Case | What to verify |
| --- | --- |
| Smallest and largest legal input | Correct result, charge, turn change and facts |
| Just outside each bound | Right reason, unchanged revision and checkpoint |
| Wrong player or expired revision | No mutation, fresh view yields the current options |
| Two ways to request the same action | Common checks hold on both paths, distinct costs apply only where intended |
| Save during a prompt | Same chooser and candidates after restore, no duplicated cost |
| A target disappears before resolution | The intended fallback runs once and settles outstanding work |
| A hidden fact differs between otherwise identical games | The other player's visible output differs only where the rules allow |
| A terminal position | All winning and losing perspectives agree, forbidden inputs fail |

## Test an ability through its public operations

Return to [the Follow exercise](composition.md#write-an-ability-that-uses-an-earlier-event). For a third case, set `book.entities[4].stun = true` and `book.entities[4].flight = true` before opening a fresh session. Repeat the same `Step` and `Respond` submissions. Expect a refusal with reason `Move.check.navigation` and check that only the first movement was recorded.

This case distinguishes two implementations that would pass the original flight test. Flight may satisfy the occupancy requirement. If the author accidentally lets it bypass every movement requirement, the stunned unit will also succeed and this test will catch the error.

## Investigate a failure

First record the settings, actor, observed revision, proposal and result. In the trusted host, read `s:diagnostic()` before another submission or answer. Keep the smallest sequence of accepted inputs that reproduces the problem.

| Observation | First place to look |
| --- | --- |
| A legal command is missing from the menu | Compare the surface's candidates with a full command probe at the same revision. |
| An eligibility query passes but the command fails | Inspect the command's extra costs, before rules and effective arguments. |
| The state looks right but a reaction fired twice | Inspect the exact fact, its action and the chain of calls. Count publications and listeners. |
| A transfer reports `membership.conflict` | Compare the current and proposed owners and fields. Check the release and acquisition are in the same transfer. |
| A result succeeded but work appears unfinished | Look for a pending request, queued work or a handled failure. Check the report's outcome. |

See [troubleshooting](../troubleshooting.md), [diagnostic codes](../decisions.md#trusted-diagnostics) and [the history API](../lua.md#inspect-history).

## Follow one rule across five surfaces

Take the [inspection example](loops.md) and freeze its declarations. Ask a second author to add a route that bypasses a review. Test the observable contract before deciding that a new primitive is needed.

| Surface | Question to answer | Check |
| --- | --- | --- |
| Authoring | What can content call and with which inputs? | Inspect `C.describe(book,{semantics=true})`. Confirm the operation, public requirements and result. Mark missing information as unknown. |
| Interaction | Who can release inspection or answer review? | Try the wrong player. Confirm unchanged save bytes and the same pending request. |
| Query | Can a player preview the next edge safely? | Compare the projected branch with the committed one at the same revision. Verify no waiver was spent by the preview. |
| Evidence | Which leg, choice and grant produced this result? | Save the source boundary. Follow `S.Time.choice` and the exact firing receipt across a restart and replay. |
| Intervention | What if another rule cancels a grant or changes control? | Fork before intervention. Compare the original and alternate outcomes, preserving unrelated changes. |

Try the [delivery test](../../tests/features/authoring/content/semantics.lua). Set the capacity first to two and then to three. Compare the public maximum, the prose reader, the action's allowed query and a submission of three. Now add a before rule that clamps the amount to two. A tool that rejects the original three without checking `mayAmend` will contradict the game. [Inspect public requirements](../semantics.md) describes which checks can be discovered.

A signature can tell a tool that a slot takes a reference. It cannot by itself tell the tool which allies are eligible, whether selection happens now or later, or which result survives cancellation. Inspect the available records, requirements and actual queries. Mark any missing meaning as unknown. Duplicating an eligibility rule in an editor gives that rule a second owner.

Try an unfamiliar combination after the isolated cases pass. Transfer an obligation while a response competes for its resources, retire the source during a private choice, then restore and finish. Record what the unchanged API expressed, what needed a game rule, what required an engine change and what remains unexplained. Measure lookup and execution cost separately.

## Change one rule

Try “whoever takes the last stone **loses**.” Keep the marker with the last taker. Make this change in a copy of [game.lua](../../../../examples/strata/stones/game.lua) saved as `practice/game.lua` and point your test at `require("practice.game")`. Write down the expected result for a single stone before opening the code.

Only the meaning of victory changes. In this fixed two-player game, replace the `Won` query's expression with `a.both(finished, a.eq(a.actor(), a.get(a.get(board, "marker"), "opponent")))`. Checking the opponent explicitly avoids naming every other entity a winner. The board itself is also an entity.

Now reverse the winner assertions in a copy of the one-stone test. The guards, marker transfer, fact and end condition should still pass unchanged. If a client or bot needs its own new winner calculation, look for a second owner of victory.

**Before adding content**, hand someone the written cases and a trace of one match. Can they tell which operation decided each result? Can they change the limit without changing the command or the interface? Use the [worksheet](worksheet.md) to repeat this process on your own game.

---

← [Connect a player](players.md) · [Handbook](README.md) · [Worksheet](worksheet.md) →
