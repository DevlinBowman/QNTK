# Goals and values

[Current direction](README.md) · [Work](work.md) · [Evidence](evidence.md)

## What success looks like

An author can name a whole behavior, use it as a part of another behavior and still address each part independently. A one-off composition deserves the same guarantees as a reusable keyword. A game with a bounded vocabulary should very rarely require changes to Strata as new content combines that vocabulary.

| Goal | What an author should be able to do |
| --- | --- |
| A · Game authoring | Define the game's vocabulary, relationships, values, selectors and actions. Express a bespoke ability by composing existing operations, conditions, scoped results and interventions. |
| B · General rules execution | Execute those declarations deterministically, including simultaneous changes, replacement, mandatory settlement, nested attempts, decisions, suspension, rollback and replay. Keep game policy in the game. |
| C · Language authoring | Expose the same definitions through aliases and composable grammatical forms. Resolve context, time and references before compiling. Report ambiguity and unsupported meaning. Test novel text independently of any training corpus. |
| Develop with the running game | [Inspect and tune](../inspector/README.md) declared behavior through public APIs. QNTK includes the inspector. Authors can ship games without it or any changes to game code. |
| Deliver a playable application | Assemble the rulebook, participants, presentation and durable recovery through one conventional entry point. Each library remains independently usable. |

**Current priority** is internal consistency across A, B and the application boundary. Language authoring depends on those guarantees. Corpus matching, suggestions and generated prose cannot establish that an ability has executable meaning.

## What must survive composition

- **One authority per answer.** Derive the constructor, accepted arguments, available results, dependencies, targeting and inspection from their owners wherever possible. A generated index must be reproducible. No independently writable duplicate history, application map or parallel rule evaluator.
- **Preserve authored distinctions.** A definition, each use inside a parent, a particular instance, a visit, a decision, an invocation and its outcomes have different lifetimes. Identical arguments or an identical board position imply no shared permission or cause.
- **Account for meaning.** Consume every rule-significant input, explicitly delegate it or reject it at the earliest meaningful boundary. Normalize once. Preserve defaults, order, multiplicity, false, zero, omissions and the difference between a deliberate skip and a lost target.
- **Preserve the source of a failure.** The same declaration or application that supplies an instruction must identify it when a check fails. Carry the original cause, the failing phase and any competing use to trusted tools. A test that merely expects rejection can miss a wrong attribution. Check which use failed and compare with the corresponding successful execution.
- **Compose constraints and results.** An Attack may establish a targeting profile and Drain may restrict it. Both survive. Interventions may replace or prevent part of an action. Later steps use the actual scoped result. A requested amount, a quote, an expenditure and an applied effect can differ.
- **Be explicit about time.** State what is captured, rechecked, recomputed or invalidated. Derive mandatory reconsideration from actual reads and canonical changes, including membership, creation, departure and previous owners. A failed attempt leaves no future decisions, queued work, draws or consequences behind.
- **Follow evidence through recovery.** Explain which use happened, under whose authority, why it was legal and which outcomes it caused. Preserve zero, one and many outcomes. Preview is speculative. A checkpoint restores state. A participant receives only authorized evidence and a new decision.
- **Keep the cost visible.** Measure opening, repeated queries, settlement, retained history, checkpoint size and recovery against realistic populations. Prefer indexed change sets, bounded retention and streaming where the owner's evidence supports them. Never discard a rule-relevant fact to improve a benchmark.

## Where a change belongs

The game defines policy, including disclosure and compatibility. Strata owns rule evaluation and evidence. Porta owns participants, issued choices and delivery. Forma owns presentation and physical interaction. Memoria owns verified storage and publication. QNTK coordinates their public contracts and failure handling.

Start at the first boundary that lost meaning. Trace analogous paths back to their inputs and side effects before adding an exception. Consolidate behavior with a common owner. Keep differences involving authority, timing, visibility or lifetime explicit.

## Reference cases

- **Chess** tests whether changing one pawn declaration changes legal movement, grants, promotion, controls, execution and inspection together. A second pawn must not inherit the first one's effects.
- **Quali** tests whether Seeking, Attack, Drain and chained results retain independent identities. A chosen X can price a bill and drive later steps even when modifiers change the debit. Quali remains an external consumer.
- **Courier and warehouse** test whether the same contracts support unfamiliar rules, scoped choices, sparse options and late rejection. Use these to catch accidental chess assumptions.

The earlier Forge and XMage research motivated reusable vocabulary and independently composable behaviors. Treat their implementations as examples and sources of adverse cases. The acceptance criteria here come from [Strata's design chapters](../libs/strata/engineering/goal/engine-design.md#iii-expressive-completeness-and-composability) and the [framework identity contract](../docs/identity.md).
