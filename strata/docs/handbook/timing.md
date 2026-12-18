# 5. Decide what happens while players wait

[Handbook](README.md) · [Subject index](index.md)

In Last Stone the player knows the amount up front. Sending `Take(2)` supplies everything the game needs. Adding a separate prompt for the number would create another place to save, resume, retry and potentially get stuck. Introduce a pause when a decision genuinely belongs later.

## Choose a timing model

| Rule on the table | Mechanism | Who moves play forward? |
| --- | --- | --- |
| Take one or two stones | Command parameter | The acting player supplies the amount with the command. |
| Reveal three tiles, then choose one | A choice inside a command | The designated chooser answers the request. |
| Let another player intervene before that answer | An interrupt | A rule authorizes the intervention while a request is open. |
| Put a spell aside while opponents respond | Queued work | The game's response rules later resolve, change or cancel the work. |
| Return an item after two rounds | A duration tied to a named clock boundary | The rule that advances the round triggers expiry. |

A prompt suspends the operation that asked the question. Queued work can sit in the game while other operations finish. A game can use both. When a spell is queued and then asks for a target, deciding who gets priority after the answer is a game rule.

See [a saved choice](../start.md#resume-the-choice), [interruption](../../tests/features/player/prompts/interrupt.lua), [queued effects](../../tests/features/queue/control/addressed.lua) and [named deadlines](../standard.md#schedule-by-named-occurrences).

## Separate activation from execution

Use `local T = require("lua.standard").Timing`. Decide what makes an ability eligible before deciding how it runs. These are the supported profile combinations.

| Activation | Execution and policy | Example |
| --- | --- | --- |
| `T.Requested` | `T.Queued` with `T.Open`, or `T.Immediate` with `T.Exclusive` | A player requests an action during an allowed phase. |
| `T.Event` | The same two execution choices, plus stable, controller or owner ordering | A listener earns a response to a particular hit. |
| `T.State` | `T.Maintained` with `T.WhileApplicable` | An attached item contributes protection while equipped. |
| `T.Proposal` | `T.Transform` with `T.OncePerProposal` and affected-controller ordering | A rule changes a proposed amount before application. |

```lua
local inspect = T.define{
    activation=T.Requested, execution=T.Immediate,
    interruption=T.Exclusive, params="source:ref",
    allowance={a.eq(a.arg("source"),a.actor()),
               a.get(a.arg("source"),"ready")},
}
```

The [timing example](../../tests/features/timing/execution/ability_timing.lua) installs requested profiles and runs the same work under different policies. Exclusive execution may still require the chooser to answer. The prompt does not give opponents a response window. Names such as Swift belong to your game. Give them an allowance, an execution policy and a lifetime where applicable.

## Choose what resolves next

Suppose a penalty and two rewards are waiting. A protection effect should resolve first even if a reward arrived later. Once protection applies, the penalty should be cancelled. The rewards should still resolve in the order earned.

Write down three decisions. Which effects take precedence? How do you break ties? What can change between earning an effect and resolving it? In this example the game ranks protection ahead of penalties and rewards, chooses the oldest item within a rank, and checks for protection again when the penalty comes up.

Use a [resolution rule](../standard.md#resolution-rules) to make those decisions once for the game. Resolve one item at a time. If protection creates another response, the next decision sees that response. The history distinguishes the cancelled penalty from a penalty that resolved and had no effect.

## Draw the commit boundaries

Suppose a sponsor promises four energy, pays one immediately and asks an ally to cover the remaining three. An opponent can take control of the ally before the answer. Here is one possible policy from the [commitment example](../../tests/features/payment/settlement/commitment.lua).

| Input | What has already happened when the host gets control back? |
| --- | --- |
| Play the ability | The sponsor paid one. The game recorded the obligation and is asking for an ally. |
| Opponent takes control of the ally | Control has changed. The intervention also awards the sponsor two energy. The original prompt is still open. |
| Answer with the offered ally | The ally no longer qualifies. The fallback settles the obligation and refunds the one paid. The intervening award stands. |

Starting at nine energy, the sponsor has eight after payment, ten after the intervention and eleven after compensation. Restoring the original nine would erase a legitimate award. A refund is a new game action with a specific amount and recipient.

One accepted submission or answer commits one input and advances the **revision**. A rejected answer rolls back that answer's work. The earlier payment and open request remain. A valid answer can instead commit a fallback. These are different outcomes, so specify both.

A declaration connects the request, costs, target policy, admission and handoff. Use [declaration evidence](../standard.md#declarations) to ask where it stopped. Use [payment receipts](../standard.md#receipts-and-reversal) to ask who supplied each part. A stopped declaration may have no work handle. A later failed effect can still have a valid payment.

If two promises and an immediate purchase draw on the same pool, give them the same allocation. The [shared account test](../../tests/features/payment/accounts/obligation_accounts.lua) checks that changing a reservation changes what can still be spent. A reversal must identify the authorized receipt and amount. The game decides whether a given failure earns compensation.

## Ask for payment during resolution

Suppose an Ability lets the opponent pay one Aura and one HP to damage the caster. If the opponent declines, their own Champion takes damage. The player who passed priority last can be someone else. Bind the payer to the target and record the decision once. Asking again can create a second payment.

Use [Payment.Resolution](../standard.md#payment-during-resolution) to supply your own terms. The [port test](../../tests/features/payment/consent/resolution_payment.lua) shows how to keep separate receipts for two charges on one voyage.

## Pick a choice policy

Write down who chooses, the minimum number of distinct candidates, when you collect the candidates and what could invalidate them.

- **Guaranteed pool.** If every player stays in the match and a choice always has a recipient, `a.choose` can safely offer live references. An empty strict choice rejects the input. A strict wait protects the live references it holds.
- **Changing pool.** Use [the standard selection builder](../../lua/standard/selection.lua). Supply `chooser`, `items`, `apply` and `unavailable`. It captures an identity and checks existence and eligibility on return. Use `recheck` if that rule differs from the original selection rule.
- **Several picks.** Decide whether a repeated target counts. If two distinct allies are required, check the distinct eligible count before charging, then account for withdrawals between picks. A nonempty first list alone proves very little.

An answer outside the offer is an input error. A previously offered ally losing eligibility is a game event. Decide whether to choose again, skip, compensate or end the effect. An everyday rule refusal should leave the caller free to correct the proposal.

## Decide when reactions see the result

Use a before rule when the design changes a proposal before it is checked. A redirect must still pass the operation's checks at its new destination. Use an after rule for a consequence of a completed occurrence. For example, a reward for reaching a destination can listen for `Moved` so that rejected moves never earn rewards.

For a simultaneous swap, write down two separate questions.

1. Must all locations be valid together? A **batch** allows the engine to validate the resulting claims as a unit.
2. Must both departure facts be visible before either listener runs? A **grouped publication** establishes that ordering.

If a reaction needs *this hit*, carry the event returned by `a.publish`. Looking up the latest hit after a reaction may find another hit that the reaction caused. [Exact receipts and grouped facts](../rulebook.md#take-an-exact-receipt-forward) explain how to follow the original action.

## Keep an earned reaction through treatment

Imagine simultaneous lethal hits that remove an observer as well as its neighbors. At which instant must the observer exist? Answer twice, once for witnessing the hits and once for admitting the response.

1. Publish the related facts together. Capture the listener, controller, trigger and any values that must survive departure.
2. Reach the declared treatment boundary. Classify the affected objects together if the game needs a shared snapshot. Apply consequences and recheck affected dependencies until stable within a bound.
3. Check the survival rule on each capture. Retain the earning or record why it lapsed. Order the eligible reactions and acquire any required decisions.
4. Admit work and check consequences created by admission before returning priority. Keep the capture distinct from the resulting work handle.

Inspect [admission waves](../../tests/features/timing/execution/admission_waves.lua) and [grouped treatment](../../tests/features/settlement/settlement_batch.lua). An after rule that searches only the surviving listeners can no longer answer who saw the hit. Rules that remove a binding before the observation boundary need to preserve the witness earlier.

## Write the settlement rules before the prompt

For each outcome, specify which input finishes the work and which earlier changes it can affect. Use the sponsor example to write the following tests.

| Outcome | What the author declares | What to check after the input |
| --- | --- | --- |
| Eligible ally chosen | Transfer the unpaid balance, settle it and award the point. | Sponsor paid one, ally paid three, obligation closed. |
| Answer outside the offer | Submit the answer through the existing request. Strata checks the offer. | Same revision, same request, no second charge. |
| Ally no longer eligible | Recheck control and settle through the fallback. | Original debit refunded once, intervening award preserved. |
| An attempt to settle again | Refuse settlement of an already closed obligation. | No additional refund or point. |

Run `ctest --test-dir build -V -R 'features/payment/settlement/commitment.lua'` to see the [implementation of the sponsor cases](../../tests/features/payment/settlement/commitment.lua) exercised. For the rejected answer case, see the [numeric prompt walkthrough](../start.md#resume-the-choice).

## Explain a failed effect

Read `s:work_state(item)` for the disposition and `s:work_issue(item)` for an operation and reason. A recovered child failure can leave an issue even when the parent succeeded. A rejection before admission may have no item at all. Read the proposal verdict instead. A suspended choice is still pending.

Give your game its own names for these results. In the Quali overlay, `Q.abilityOutcome(s,item)` joins the underlying work state with any Fail, Fizzle and issue evidence. The [nested failure test](../../tests/features/outcomes/grouping/loop_outcomes.lua) follows a child and a parent independently. Decide which result controls the next step before adding a refund or retry.

## Distinguish a wait from a stall

An empty list of buttons can mean “your opponent is choosing,” “the game is over,” or “no one can advance.” To tell them apart, check the terminal condition, who owns any open request, outstanding automatic work, external wake-ups and viable inputs for every relevant actor.

In Last Stone, every nonempty pile permits the marker holder to take one. Every accepted take makes the pile strictly smaller. Those two observations explain why the player can always take at least one stone before victory and why legal play must end. A timer, forced pass or repeatable response in another game will need its own argument.

Strata reports detected problems such as an empty strict choice or a contradictory location. It cannot infer every transition your host might supply. A trusted host can [observe progress](../decisions.md#progress-evidence) and distinguish incomplete evidence from a stalled mandatory continuation or session. Mark evidence complete only when every way to resume is covered. Reporting does not choose a recovery rule for your game.

**Your turn.** Pause your written example at each player decision. Circle writes already committed. For each pending obligation, name what closes it on success, a bad answer, loss of eligibility and cancellation. Try saving and restoring at that exact boundary.

---

← [Compose mechanics](composition.md) · [Handbook](README.md) · [Connect a player](players.md) →
