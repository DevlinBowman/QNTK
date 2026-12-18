# What the public API actually did

> Historical references to external game files and commands use the original sandbox layout.

[Audit findings and priorities](index.md) · [Design tests](design-tests.md)

These are small headless experiments against the public Strata API. Run them from the [project root](../../README.md) after building the library. Substitute the local library filename on other platforms.

```sh
luajit tools/audit/run.lua build/libstrata.dylib
```

The observations below record the baseline. I1 and I3 have since changed. I2 now has an explicit recovery path for authors who choose it. The [runner](../../tools/audit/run.lua) checks setup and positive controls and prints the outcomes under investigation. It deliberately lives outside the regression suite. A successful exit can include undesirable outcomes. Once a policy is agreed, turn the relevant case into a regression test with the required result.

R1 and R2 extend a local copy of the duel specification at setup. All other fixtures are small invented games. The original probes required no changes to production rules or native source. These experiments test the boundaries of the public vocabulary. They do not establish that any particular released Card triggers these outcomes.

## Interaction model

[Reproduce I1–I4](../../tools/audit/interaction.lua)

### I1 · An accepted takeback changed the subject of a later operation

**Current result.** The probe now passes a typed event. Undo fails with a stale event, Credit stays at 11 and replay is byte-identical. The [regression test](../../tests/features/history/corrections/occurrences.lua) also checks valid prefix references and omission. R2 still exercises a trusted program. Direct writes in a restricted Ability are [rejected at admission](../../tests/features/authoring/actions/rulebook.lua).

**Original observation.** An empty command preceded a pair of Paid facts, for 11 and 29. Credit accepted the first fact's position as an integer. It credited 11. Retracting the empty command replaced its two rows with one marker. Credit ran again against the same position, now occupied by the second Paid fact. The balance became **29**. Replaying the rebuilt transcript yielded byte-identical state.

[Survivor validation](../../src/runtime/replay.cpp#L6) checks live references, identities and list handles. The earlier contract represented evidence positions as integers. [Event argument lookup](../../src/runtime/history.cpp#L122) checks the named definition and row kind, which both facts share. This is a silent identity change within an authored takeback. The API documents positions as branch-local. Nothing in the input type tells the replayer that this integer carries a dependency.

Preserve the distinction between “the first payment remaining after reconstruction” and “the payment I identified earlier.” The former may recompute. The latter must retain its referent or reject the rebuild. A conservative initial implementation can reject references beyond the common prefix. Remapping needs proof of identity. An integer amount equal to a row number must remain valid.

### I2 · A legal interrupt left a committed request with no successful answer

**Current result.** The original strict `choose` plus rejecting guard still reproduces this dead end. Use [R.choose](../../lua/standard/selection.lua) for a choice whose candidates may leave or change eligibility. Its required unavailable branch runs after an invalidated answer or on an empty initial pool. In the [settlement test](../../tests/features/payment/settlement/commitment.lua), an interrupt changes control or retires the only target. The restored answer settles the request, preserves the interrupt's independent gain and compensates the debit once.

**Strict choice probe.** Use spent one energy and offered the sole eligible target. A control fork could answer. An interrupt made that entity ineligible while leaving it alive. After restore, the one answer was still offered and failed the live guard. Energy stayed at zero. The rejected answer preserved the exact waiting state. This fixture has no recovery command.

A [pause commits the input so far](../../src/runtime/transaction.cpp#L65). [Answer validation](../../src/runtime/transaction.cpp#L37) protects the request, chooser and offered value. It cannot infer the game's eligibility predicate. An atomic attempt [cannot suspend](../../src/runtime/execute.cpp#L62). A game can explicitly branch and settle after answering, or restrict its interrupts. Today each author must arrange that recovery. A full rollback might incorrectly erase the intervening player's accepted action.

### I3 · A pending reference expired before its procedure could inspect it

**Current result.** Retirement now fails while a live reference is required by queued work. Resolution succeeds and leaves depth zero. [Addressed work tests](../../tests/features/queue/control/addressed.lua) also exercise controller protection, copies and retargeting below the top of the stack.

**Original observation.** A procedure accepted a target as `ref` and checked liveness. Immediate resolution succeeded. Retiring the unlinked target first was legal. Resolution then failed with `unknown entity 2` and left the queue depth at one. [Frame admission](../../src/runtime/execute.cpp#L5) validates arguments before entering the body.

This is a useful guarantee for mandatory live arguments. For optional survival, capture an `id` and test existence before recovery, as in [inheritance](../../tests/features/state/creation/inheritance.lua). For source-bound work, use [links](../../tests/features/queue/control/links.lua). For frozen groups, recheck members against a live selection. A work controller must stay live until the work resolves, is canceled or changes hands. Games must still specify how to handle loss of eligibility without retirement.

### I4 · A route revealed a hidden game fact

Two otherwise identical fixtures differed in a face-down flag belonging to player two. Player one could read the flag in neither view. The number of advertised Challenge routes changed from zero to one. [Discovery](../../lua/viewer.lua#L40) runs candidates against full state. Whether an available action is public information is a game decision. Field visibility alone cannot make two observations indistinguishable. Check offers, rejection reasons, previews and explanations under the same audience policy.

## Game definitions

Reproduce R1–R5 (`tools/audit/rules.lua`)

| Case | Observation | Interpretation |
| --- | --- | --- |
| R1 | A phase Step and a new command invoking the duel's Move both rejected the occupied destination. The save was unchanged. | Shared execution works today. An Ability can inherit the procedure. |
| R2 | Another admitted command wrote the same occupied coordinate directly. It produced zero Move completions. | A trusted author can implement legitimate other actions, or accidentally bypass the rule. The catalog cannot distinguish those authorities. |
| R3 | A separate one-destination rulebook used one pure decision for a query, a phase caller and an Ability caller. All 64 states agreed with a separate truth calculation. 29 allowed movement, 35 rejected it. Only successful phase moves spent the allowance. All 128 executions replayed. | Composition of these policies is already possible in Lua declarations. This fixture deliberately excludes geometry, actual status lifetimes and other Quali restrictions. |
| R4 | Adding a before rule to the existing Open query failed at setup with `queries cannot have rules`. | [Query purity](../../src/api/catalog.cpp#L49) is valuable. A query can consult grants or precomposed contributions, but an independent author needs an explicitly offered point of variation. |
| R5 | When the destination was open, checking a restriction and waiving it produced the same row kinds and names, `begin.Act → rule.Permission → finish.Act`. | A [rule row](../../src/runtime/execute.cpp#L32) proves entry. The seed states differed. Recovering the branch requires knowing the program or explicitly recording the decision. |

R3 varies mover Flight, Grounded, Tiny and Stun, plus presence and Tiny on the other occupant. Grounded suppresses Flight. A distinct Tiny permission survives that suppression. The occupant can be present without blocking. The self-movement restriction remains independent. The Quali Status catalog (`quali/src/rules/statuses/catalog.lua#L21`) also gives Tiny a separate targeting consequence, outside this movement fixture.

## Abilities

[Reproduce A1–A5](../../tools/audit/abilities.lua)

| Case | Observation | Interpretation |
| --- | --- | --- |
| A1 | Protection checked the original target before another rule redirected to a protected entity. The entity was marked. Reversing registration order rejected the action. | Both executions obey [stored rule order](../../src/runtime/execute.cpp#L32). A rulebook must declare whether protection constrains the original proposal, final target, or both. Today a body guard can enforce final legality. |
| A2 | A transferred one-use grant awarded one point to the new holder. A nested matching fact did not award another. Replay agreed. | [Watch](../../lua/standard/watch.lua#L78) captures values and spends before responding. This is a sound pattern for a use earned on match. |
| A3 | A Permanent was an enemy at declaration and friendly after control changed. After restore the resolving procedure saw frozen true, live false, controller 1 and submitting actor 2. | References, explicit snapshots and controller inheritance work together. The author carried the frozen answer as a parameter and explicitly checked the domain. |
| A4 | A reaction reading the live value saw 1 if an earlier reaction changed it, 0 in reverse order. Reading the value at the fact's anchor returned 0 in both orders. | The runtime already distinguishes publication from current state. Capturing field values alone does not freeze the eligible set of listeners or their ordering rights. |
| A5 | A one-use include modifier tried to add an existing member. The list stayed unchanged and the grant was exhausted. | [Modifier folding](../../lua/standard/modifiers.lua#L18) spends on a matching layer. “Next match,” “next actual change” and “next settled success” require distinct consumption policies. |

The combination matters. A2 prevents double spending during recursion. Moving all consumption to the end would lose that protection. For a charge contingent on success, reserve it against reentry, settle once on the chosen outcome, and release it on specified failure paths. That policy needs tests across interruption as well as synchronous denial.
