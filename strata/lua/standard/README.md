# Finding a Strata rule

Start with [the standard exports](../standard.lua) if you know the Lua call. The root files include game-facing imports. For example, [payment.lua](payment.lua) connects the payment API to the implementations under [payment/](payment/). Keep those imports stable when moving an implementation.

## From a declaration to a rulebook

| What are you changing? | Start here |
| --- | --- |
| What an author can pass to an Action or Concept | [Typed constructors](authoring/definition.lua), [parameters](authoring/parameter.lua) and [contracts](authoring/contract.lua) |
| Which named definitions a game registers | [The definition group](definitions.lua) registers declarations. [The symbol catalog](symbols.lua) tracks identity and [application tracking](symbols/applications.lua) records each use. |
| How to construct a query, fact or procedure | [Definition builders](definition.lua) create native declarations. [Transformations](composition/transformations.lua) derive edited copies. |
| How fragments become one book | [Fragment assembly](composition/fragments.lua) orders rules. [Ownership](composition/ownership.lua) recognizes shared rows. [Linking](composition/linking.lua) resolves references once the providers are present. |
| Which operations a content author can see | [Content](content.lua) publishes the interface. [Vocabulary](authoring/vocabulary/) describes requirements, inputs and fact fields. |

## Follow a payment

1. [Declare an offer](payment/offers/declaration.lua), [register its costs](payment/offers/registration.lua) and [compile its methods](payment/offers/compilation.lua).
2. [Cost instruments](payment/costs/instruments.lua) supply checks for resources, selections and operations. [Pricing](payment/pricing/) computes the bill and the matching quotes.
3. [Consent](payment/consent/) determines which method the supplier accepts. [Reservations](payment/selection/reservations.lua) check whether selections can be satisfied together.
4. [The settlement plan](payment/settlement/plan.lua) freezes the terms before spending. [Receipts](payment/settlement/receipts.lua) record the debits used for [reversal](payment/settlement/reversal.lua).

## Distinguish similar paths

| Question | Where to look |
| --- | --- |
| When does the game advance? | [Clock](clock.lua) compiles the stage graph. [Clock transitions](time/clock/) track visits and continuations. [Scheduling](time/scheduling/) handles deadlines. |
| When can an Ability run? | [Timing](timing.lua) connects [reaction capture and delivery](timing/reactions/), [admission and resolution](timing/execution/) and [edits to pending work](timing/pending/). |
| Who can act on the queue? | [Participants](participants/) supply the roster, [priority](priority.lua) controls responses, and [pending work](pending.lua) exposes the queue and its interventions. |
| What should happen after a change? | [Settlement](settlement/waves.lua) rechecks affected subjects until mandatory work is stable. [Payment settlement](payment/settlement/) only handles spending and receipts. |
| What did an action produce? | [Consequence discovery](consequences.lua) determines which facts are public. [Outcome expressions](outcomes/authoring/) describe the requested reads. [Compilation](outcomes/compilation/) installs permitted reads in the rulebook. |

[Find an executable example](../../docs/handbook/map.md) · [Review ownership](../../engineering/audit/ownership.md) · [Check source assignments](../../tools/audit/ownership_sources.py)
