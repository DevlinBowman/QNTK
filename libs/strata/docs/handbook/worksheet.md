# Design worksheet

[Handbook](README.md) · [Subject index](index.md)

Use one copy for each player decision or automatic rule you need to explain. Skip questions that do not apply. When a question is unresolved, record a small example that would distinguish the possible answers.

## Copy this for your game

```text
Rule name and original wording
  What does the player believe will happen?
  What does the wording leave undecided?

Worked turn
  Before | Who acts | Proposal | Decision | After | What others observe
  Success
  Refusal
  Boundary or interruption

State
  Which things need identities? Which are interchangeable?
  For each value, who initializes it and who may change it?
  What can be derived? Which settings can a designer tune?
  Which combinations must be impossible? What enforces that?

Rulebook vocabulary
  Concept | What qualifies? | Which state can change the answer?
  Relation | Who is asking? | Which subject? | What connects them?
  Action | Requirements | Changes | Fact or other result
  Command | Actor | Player arguments | Action called | Entry cost
  Ability | Exported calls it needs | What differs from the command?

Enforcement
  Which checks apply to every caller? Which belong to one entry point?
  Which condition can an exception satisfy? What must it still respect?
  What must a refusal leave unchanged?

Timing
  What commits together? What has already happened at each pause?
  Who may answer or interrupt? What if the options disappear?
  What closes each cost, promise, timer or queued effect?
  What marks the end? How can play advance before then?

Composition
  Which standard mechanic already owns this decision?
  What identifies the package, action, individual fact and work item?
  Which values freeze at declaration, observation or payment?
  Which values must be read again at selection or resolution?
  What happens if the source leaves before treatment or admission?
  Which visit or frame ends a grant, a deadline or an agreement?

Evidence and audience
  What can an independent tool learn from the public declaration alone?
  Which query checks the rule and which interventions can change it?
  Which fact records completion? Which reactions need its exact identity?
  What may each player, spectator and preview see?
  What stays in the trusted host?

Verification
  Which case would fail if the wrong owner made this decision?
  Which state, event, refusal reason and replay result do you expect?
  What is the smallest change that should leave the other rules intact?
  Can an unfamiliar combination use the same public API?
  What needed content, rulebook or engine changes? What is still unknown?
```

## Borrow a tool

> A hero may equip one tool from their own pack. Return it to the owner's vault after two round endings. The hero can put it back in their pack early.

This example adapts the [inventory game](../../../../examples/strata/inventory.lua). Try to identify the two meanings of “return” before reading further.

### Work out the decisions

| Before | Proposal or occurrence | Expected result |
| --- | --- | --- |
| Lee's pack contains a compass, gear slot empty | Lee equips the compass | One move from pack to gear. Two round endings remain. |
| Lee has the compass equipped | Lee tries to equip a second item | Refuse. The original loan remains unchanged. |
| Compass equipped with one ending left | Lee returns it early to a free pack cell | Move to pack, cancel the deadline. |
| Compass equipped with one ending left | The round ends | Move to vault. The tool is no longer equipped. |
| The compass was returned early | The old deadline arrives | No second move. |

Early return and expiry both detach the tool. They differ in destination, trigger and player authority. Share the transfer machinery. Give the two transitions separate names, `PutBack` and `Reclaim`. A single “return” button that always moves to the pack would quietly rewrite the expiry rule.

### Assign ownership

| Question | Owner |
| --- | --- |
| Is this the same tool after the move? | The tool's entity identity survives transfers. |
| Where is it? | Pack, gear and vault participate in the same exclusive location group. |
| May this player equip it? | The trusted equip operation checks control. Gear capacity limits each hero to one item. |
| When does the loan begin? | A reaction to successful attachment starts the loan. A refused attempt starts nothing. |
| What counts as a round? | A named stage of the game clock. Submissions and journal rows can occur many times in one round. |
| What ends the timer early? | A reaction to detachment cancels an outstanding duration. |
| What can the player inspect? | The host publishes approved information about that player's pack and loan. |

### Check the assumption that could break the design

Who is “the owner” if a player can lend an equipped item to someone else? In the example the wearer identifies the vault recipient. If your rules permit trading during a loan, the original lender and the current wearer can differ. Decide which one should receive the tool. Preserving the original lender may require recording that identity when the loan opens.

That one counterexample justifies storing an additional fact about the loan. Until such a rule exists, duplicating the wearer as a separate owner would give you two values to maintain.

Run the [inventory walkthrough](../standard.md#try-the-example) and inspect [its tests](../../tests/features/space/grid/inventory.lua). Then copy the worksheet for one decision from your own game.

---

← [Test the design](testing.md) · [Handbook](README.md) · [Subject index](index.md) →
