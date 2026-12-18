# Authoring subject index

[Strata documentation](../README.md) · [Handbook](README.md)

[API map](map.md) · [Chapter index](README.md#chapter-index) · [Design worksheet](worksheet.md) · [Lua methods](../lua.md) · [Native instructions](../api.md#instructions)

Look up a rule in ordinary game language or by its Strata name. Follow the links to a design decision, worked example or reference page.

[A–C](#a-to-c) · [D–H](#d-to-h) · [I–M](#i-to-m) · [N–R](#n-to-r) · [S–Z](#s-to-z)

## Find a reusable mechanic

- [Discover public requirements](../semantics.md) · [Compose from prose](../prose.md) · [Verify packages](testing.md#verify-the-rulebook-before-play)

- [Repeated visits and conditional routes](loops.md) · [Extra turns](loops.md#insert-an-extra-turn) · [Pass agreement](loops.md#decide-who-releases-a-gate) · [Queued grants](loops.md#count-the-opportunities-that-matter)
- [Timing profiles](timing.md#separate-activation-from-execution) · [Captured reactions](timing.md#keep-an-earned-reaction-through-treatment) · [Fail and Fizzle](timing.md#explain-a-failed-effect)
- [Action and chain identity](composition.md#keep-the-whole-action-and-its-parts-addressable) · [Five API surfaces](testing.md#follow-one-rule-across-five-surfaces)

## A to C

- **Abilities** — [Author a response](composition.md#write-an-ability-that-uses-an-earlier-event) · [Write an Ability](../rulebook.md#write-an-ability-against-the-published-operations)
- **Actions** — [Sharing an operation](composition.md#when-to-share-an-action) · [Action and chain boundaries](../rulebook.md#actions-chains-and-grouped-facts)
- **Actor** — [Who supplies the player identity](rules.md#give-a-proposal-a-precise-meaning) · [Bind a player](../players.md#bind-the-player-on-the-host)
- **Amendments** — [Before rules and redirects](timing.md#decide-when-reactions-see-the-result)
- **Arguments** — [Command signatures and bounds](turn.md#turn-the-written-checks-into-a-command)
- **Authority** — [Assign decisions](composition.md#give-each-decision-an-owner) · [Check control](../rulebook.md#define-the-rules-once)
- **Batches** — [Atomic transfers](state.md#when-one-field-is-insufficient) · [Grouped facts](timing.md#decide-when-reactions-see-the-result)
- **Bots** — [Reusing commands](composition.md#give-each-decision-an-owner) · [Probing commands](../lua.md#check-a-proposal)
- **Build instructions** — [Run Last Stone](README.md#meet-last-stone) · [Loading problems](../troubleshooting.md#build-and-loading)
- **Cards** — [Exactly one location](state.md#when-one-field-is-insufficient) · [Expose operations to content](composition.md#decide-what-content-may-do)
- **Checkpoints** — [Save and resume](../start.md#resume-the-choice) · [Compatibility](../troubleshooting.md#a-saved-match-will-not-load)
- **Choices** — [Arguments or prompts](timing.md#choose-a-timing-model) · [Unavailable choices](timing.md#pick-a-choice-policy)
- **Clocks** — [Round endings](worksheet.md#borrow-a-tool) · [Deadlines](../standard.md#schedule-by-named-occurrences)
- **Commands** — [Build Take](turn.md#turn-the-written-checks-into-a-command) · [Submit and answer](../lua.md#submit-and-answer)
- **Compile checks** — [Find missing declarations](testing.md#verify-the-rulebook-before-play) · [Logic warnings](testing.md#interpret-logic-warnings) · [Collect reports](../lua.md#check-a-rulebook-or-ability-package)
- **Concepts** — [Author a concept](state.md#author-a-concept-and-a-relation) · [Extend a concept](../rulebook.md#define-the-rules-once)
- **Contradictions** — [Invariants](state.md#write-down-what-must-always-hold) · [Membership constraints](../api.md#membership-fields)
- **Costs** — [Commitment and refunds](timing.md#draw-the-commit-boundaries)

## D to H

- **Deadlocks** — [Waiting or stalled](timing.md#distinguish-a-wait-from-a-stall) · [Progress observer](../decisions.md#progress-evidence) · [Explore reachable positions](testing.md#explore-reachable-positions)
- **Derived values** — [One source of truth](state.md#one-question-one-source-of-truth)
- **Diagnostics** — [Investigate a failure](testing.md#investigate-a-failure) · [Codes and outcomes](../decisions.md#trusted-diagnostics)
- **End of game** — [Victory conditions](state.md#one-question-one-source-of-truth) · [Final move test](testing.md#check-the-final-move)
- **Entities** — [Identities and interchangeable units](state.md#classify-the-nouns)
- **Equipment** — [Tool loan example](worksheet.md#borrow-a-tool)
- **Events** — [Record an occurrence](rules.md#give-a-proposal-a-precise-meaning) · [Exact receipts](../rulebook.md#take-an-exact-receipt-forward)
- **Exceptions** — [Permissions and grants](composition.md#add-a-narrow-exception)
- **Exports** — [Public calls for content](composition.md#decide-what-content-may-do)
- **Expressions** — [Setup versus play](turn.md#name-the-things-that-change)
- **Facts** — [What happened](rules.md#give-a-proposal-a-precise-meaning) · [When reactions fire](timing.md#decide-when-reactions-see-the-result)
- **Fields** — [Defaults and overrides](turn.md#build-the-rulebook)
- **Files** — [Organize a growing game](composition.md#organize-files-around-decisions)
- **Forks** — [Explore alternatives](testing.md#expand-the-cases-deliberately)
- **Guards** — [Checks and refusals](turn.md#turn-the-written-checks-into-a-command)
- **Hidden information** — [Disclosure checklist](players.md#check-for-accidental-disclosure)
- **History** — [Retention and checkpoints](../performance.md#choose-a-history-policy) · [Find the fact](testing.md#check-the-final-move) · [Journal calls](../lua.md#inspect-history) · [Save a long match](../performance.md#save-a-long-match) · [Nested intervals](../standard.md#nested-history-intervals)
- **Host** — [Play a match](turn.md#play-the-match) · [C example](../native.md)

## I to M

- **Identity** — [Live references, persistent identities and occurrences](state.md#decide-how-long-identity-lasts)
- **Interrupts** — [Who may intervene](timing.md#choose-a-timing-model) · [Example](../../tests/features/player/prompts/interrupt.lua)
- **Invariants** — [Enforce valid states](state.md#write-down-what-must-always-hold)
- **Last Stone** — [Rules and setup](README.md#meet-last-stone) · [Game](../../../../examples/strata/stones/game.lua) · [Tests](../../tests/features/authoring/analysis/stones.lua)
- **Legality** — [Candidate generation](players.md#let-the-command-decide-legality) · [Queries and full probes](../decisions.md#check-a-set-of-proposals)
- **Locations** — [Exclusive and required membership](state.md#when-one-field-is-insufficient)
- **Movement** — [Shared action, different costs](composition.md#when-to-share-an-action)

## N to R

- **Ownership** — [Architectural responsibilities](composition.md#give-each-decision-an-owner) · [Owner versus wearer](worksheet.md#check-the-assumption-that-could-break-the-design)
- **Parameters** — [Draft a signature](rules.md#draft-a-command-signature)
- **Pauses** — [Commit boundaries](timing.md#draw-the-commit-boundaries) · [Resume a choice](../start.md#resume-the-choice)
- **Performance** — [Narrowing candidates](players.md#let-the-command-decide-legality) · [Measurement](../performance.md)
- **Permissions** — [Narrow exceptions](composition.md#add-a-narrow-exception) · [Ordering and consumption](../rulebook.md#add-a-permission-without-changing-move)
- **Players** — [Public views](players.md#describe-the-public-view) · [Player decisions](../players.md#submit-an-offered-command) · [Message reference](../players.md#message-reference)
- **Previews** — [Forecast an action](players.md#submit-a-published-route) · [Hidden outcomes](players.md#check-for-accidental-disclosure)
- **Probes** — [Test a refusal](testing.md#prove-a-refusal-changes-nothing) · [Status values](../decisions.md#check-a-set-of-proposals)
- **Procedures** — [Trusted shared work](composition.md#when-to-share-an-action)
- **Queries** — [Derived answers](state.md#one-question-one-source-of-truth) · [Read state](../lua.md#read-state)
- **Queued work** — [Timing models](timing.md#choose-a-timing-model) · [Examples](../../tests/features/queue/control/addressed.lua)
- **Reactions** — [Publication order](timing.md#decide-when-reactions-see-the-result)
- **Resolution** — [Choose what resolves next](timing.md#choose-what-resolves-next) · [Declare precedence](../standard.md#resolution-rules)
- **Refunds** — [Compensate a payment](timing.md#draw-the-commit-boundaries)
- **Rejections** — [Test rollback](testing.md#prove-a-refusal-changes-nothing) · [Rule feedback](../decisions.md#react-to-a-rejected-action)
- **Relations** — [Define a role relative to another entity](../concepts.md#the-vocabulary-of-a-rulebook) · [Declare a relation](../rulebook.md#define-the-rules-once)
- **Replay** — [Check the final state](testing.md#check-the-final-move) · [Branch and restore](../lua.md#branch-and-restore)
- **Retries, revisions and routes** — [Submit a player decision](players.md#submit-a-published-route)

## S to Z

- **Settlement** — [Specify the outcomes](timing.md#write-the-settlement-rules-before-the-prompt)
- **Settings** — [Initial values and limits](turn.md#build-the-rulebook)
- **Stalls** — [Check for progress](timing.md#distinguish-a-wait-from-a-stall)
- **State** — [What to store](state.md#classify-the-nouns)
- **Targets** — [Recheck eligibility](timing.md#pick-a-choice-policy)
- **Tests** — [Choose the cases](testing.md#expand-the-cases-deliberately) · [Test a permission](testing.md#test-an-ability-through-its-public-operations)
- **Transfers** — [Atomic location changes](state.md#when-one-field-is-insufficient) · [Inventory](../standard.md#try-the-example)
- **Turns** — [Written examples](rules.md#play-one-turn-badly) · [Implement a turn](turn.md)
- **Variants** — [Change who wins](testing.md#change-one-rule)
- **Victory** — [Terminal state](testing.md#check-the-final-move)
- **Visibility** — [Check for disclosure](players.md#check-for-accidental-disclosure)
- **Worksheet** — [Copy the template](worksheet.md#copy-this-for-your-game)
- **Zones** — [Locations and claims](state.md#when-one-field-is-insufficient) · [Declare zones](../standard.md#declare-structure-and-policy)
