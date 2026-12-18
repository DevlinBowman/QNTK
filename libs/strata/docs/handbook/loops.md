# 3A. Compose a recurring turn

[Handbook](README.md) · [API map](map.md) · [Subject index](index.md)

Last Stone can pass the marker in one command. Suppose each turn now includes an inspection, an optional review and a dispatch. The dispatcher automatically spends the oldest waiver to skip review when one is available. Two waivers issued by different sources should pay for two different reviews. The reviewer may leave and resume later.

Keep the three questions separate. **Where are we?** The clock names the stage and the enclosing visit. **Can play advance?** The match checks input, holds and the continuation policy. **Who can advance it?** A command checks authority, or a priority cycle requires agreement. A stage name alone answers only the first question.

[Run the complete inspection example](../../tests/features/match/scheduling/handbook_loop.lua) with `ctest --test-dir build -V -R handbook_loop` after rebuilding. These excerpts use `S = require("lua.standard")`, `a = require("lua.author")` and `D = require("lua.standard.definition")`. The desk is entity 3. Player 1 dispatches and player 2 reviews.

## Give each visit an identity

```text
idle -> leg [ inspect -> review -> send ] -> done
                |                   |
                +---- waiver ------>|
                ^                   |
                +---- next leg -----+
```

Put the three stages in a scope named `leg`. Set `sequence=true` on the clock for ordinary edges. At joins and restarts, use `from` to name the complete list of legal predecessors.

```lua
{name="inspect", from={"idle","send"}, restart="leg",
    released={branches={
        {when=a.invoke("Waiver.active",desk), to="send",
            before={a.emit("Used",desk)}},
        {to="review"},
    }}}
```

The first true branch wins. A final unconditional branch gives every decision an outcome. The read-only query `Trip.choose.inspect` returns a branch number. It cannot spend a waiver. Executing this continuation records the branch before its steps run. A later change to the predicate cannot rewrite a decision that is already waiting for input.

Use `restart="leg"` because returning to inspection starts a *different* leg even though the cursor never left the group. The old exit cites the opening it closes. An enclosing Match can remain open for many legs. A named set such as `manual={"inspect","send"}` would select both stages for a rule without creating another visit.

## Count the opportunities that matter

```lua
local waiver = S.Time.schedule("Waiver", {
    event="Used", key="desk", queued=true,
})
```

Compose this library with the clock and a fact declared as `D.fact("Used","desk:ref")`. Each `a.invoke("Waiver.enqueue",desk)` registers one use. The oldest outstanding grant supplies the next use. A request, an answer and a failed attempt can all happen between two uses. None of them counts as `Used`.

| Moment | Where is play? | What evidence should exist? |
| --- | --- | --- |
| Issue two waivers | First inspection | Two registrations. The first is still next. |
| Preview the dispatcher’s command | Same inspection | No new use or choice. |
| Release the first inspection | First dispatch | One firing linked to the first registration and the exact Used event. |
| Return to inspection | Second leg | A new leg opening. The second waiver remains. |
| Repeat and start a third leg | Third inspection | Both grants have fired once. |
| Release without a waiver | Review | Only player 2 receives the pending request. |
| Restore and confirm | Third dispatch | The same visit continues. Review runs once. |

If a new grant should **replace** a previous deadline, choose the default schedule and call `.start`. If every grant must keep its origin, use `queued=true`. If the rule simply lasts until this leg ends, use `S.Time.duration("Loan",{clock=clock,scope="leg",edge="exited"})`. The occurrence that counts is a game decision.

## Decide who releases a gate

The sample gives one player authority. A successful command calls the match's generated release procedure.

```lua
D.command("Next","",{
    a.guard(a.eq(a.actor(),a.ref(1)),"dispatcher only"),
    a.invoke("Run.release"),
})
```

The match enters review automatically when required. The review's own automatic continuation prompts player 2 before entering dispatch. Automatic progression can therefore stop at an input request. The host answers it through `s:answer` and lets the suspended execution finish.

For a two-player vote instead, put the release call in the priority definition's `advance` steps. The following policy fragment requires a published leg and lets agreement survive a change of stage within it.

```lua
window = a.either(a.invoke("Trip.is.inspect"),a.invoke("Trip.is.send")),
passBoundary = a.invoke(clock.scopes.leg.visit),
advance = {a.invoke("Run.release")},
```

The window includes the two gates and excludes automatic review. For fresh consent at every stage, use `a.invoke("Trip.boundary")`. The [voting test](../../tests/features/match/priority/priority_visits.lua) moves between stages, restarts a leg, and changes the boundary during a reaction to the final pass. Decide separately who receives priority after resolution. An empty Stack can still leave a response window open.

## Ask what actually happened

```lua
local status = S.Match.inspect(s,1,"Run")
local opening = status.boundary
local leg = status.visits.leg
assert(s:submit(1,"Next",{}))
local choice = S.Time.choice(s,1,"Trip",opening)
```

Run this while inspection is waiting for the dispatcher. The saved stage opening identifies the decision. The leg opening identifies the larger visit. Ask for `choice.to` to explain why the route changed. To identify the waiver, follow the matching `Waiver.fired` receipt to its origin and boundary. A new inspection may already be active by the time a host asks.

**Try a variation.** Author a route that bypasses inspection because the vehicle is already cleared. Put that branch before the waiver branch and omit `Used` on it. Predict which grant is still owed.

## Insert an extra turn

Now suppose players agree to finish a turn, but a bonus entitles the active player to a second turn before scoring. Will changing the scoring rule during the bonus turn change the destination? This example preserves the agreement to score.

```lua
{name="end", released={branches={
    {label="return", resume=true},
    {label="extra", when=a.get(board,"bonus"), to="play",
        defer={at="end",to="score"},
        before={a.set(board,"bonus",false)}},
    {label="skip", when=a.get(board,"skip"), to="done"},
    {label="normal", to="score"},
}}}
```

The [extra turn test](../../tests/features/match/clock/extra_turn.lua) puts `play` and `end` in a Turn scope. Returning to `play` restarts the Turn. The players vote again. On reaching `end` the first branch applies only if the innermost return is due there. That branch takes precedence over the new value of `skip`. Another game can put a different branch first.

The schedule stores the obligation to visit `score` in the journal. The return identifies the precise deferred edge it used. A trusted game rule can deliberately abandon outstanding returns. The test forks before the second vote and does that in one fork. Only that fork skips scoring.

The [nested inspection test](../../tests/features/match/clock/clock_routes.lua) inserts two different sequences and pauses during an inner return. Each return uses its own destination. [Deferred destinations](../standard.md#deferred-destinations) explains how to inspect that history. All stage definitions and legal edges are supplied at setup. The match chooses when to use them.

---

← [Build a turn](turn.md) · [Handbook](README.md) · [Compose mechanics](composition.md) →
