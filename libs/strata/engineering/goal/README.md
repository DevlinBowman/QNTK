# Current goal for Strata

**Minimize the concepts an author must learn about Strata to describe a game.** Apply [World and History](world-and-history.md) to every authoring feature. An author should be able to follow a game concept into play and ask what happened using the same vocabulary. Strata owns the machinery that makes those answers possible.

The [implementation guide](implementation-guide.md), approved December 16, is normative for Strata and all consuming games. Use Giant Scorpion as the reference case for typed composition and apply the acceptance criteria to new work and migrations.

The [approved Strata Engine Design](engine-design.md) preserves the two chapters accepted on December 13, 2026. On December 14, [Chapter III](engine-design.md#iii-expressive-completeness-and-composability) added expressive completeness and closure under composition to the goal for **every** family below. Keep implementation evidence separate from the approved text.

Keep the kernel independent of game rules. Give common mechanics first-class public contracts backed by native execution, whether they require a dedicated subsystem or compile to existing primitives. Keep the game vocabulary, policy and content in the standalone overlay. A host should be able to author, invoke, query, inspect and intervene in a mechanic through the same definition.

[Chapter IV](engine-design.md#iv-ownership-throughout-the-lifetime-of-a-concept) adds the ownership requirement approved on December 15. Apply it to the kernel, standard mechanics, authoring and interaction APIs. Review [the ownership audit](../audit/ownership.md) when introducing or changing a concept.

## Applicative Engine and Declarative Library

Lua supplies the **Declarative Library**. It defines Strata’s standard vocabulary, reusable mechanics, compositions and authoring forms. A game can supply its own definitions through the same public contracts. The host binding translates declarations, requests and results.

The C++ **Applicative Engine** arbitrates the facts that follow from those declarations. It accepts any well-formed input expressible through its contracts. It owns identity, types, expression evaluation, relationships, collections, constraint checks, execution, scheduling, transactions, history, attribution, inspection and optimization. Its decisions must be independent of the vocabulary and language used to express the input.

When two consumers ask related questions, identify the common fact and its owner. For example, the compiler knows which operations an instruction can invoke. A host can select entry points for a match or request a diagnostic for the whole catalog. Both answers must follow the same admitted relationships.

## Decision before an engine change

> **What is the irreducible logical capability that makes this behavior possible, and can Strata already express it without acquiring any knowledge of the game that requires it?**

Try the public contract with the game rulebook held fixed for new content, and Strata held fixed for new game rules. A new Card should ordinarily change only content. A new game concept should ordinarily change only the rulebook. **Strata should make the correct implementation the easiest implementation.**

If the existing contract works, use it. If authoring is awkward, improve the declaration. If execution is expensive, measure and optimize it behind the API. Repair defects at the responsible owner. Before introducing a new mechanism, document a counterexample, the precise missing distinction, its narrowest owner, an independent use, paths to retire and compatibility with suspended work, saves and replay.

## Game standard library

Apply [complete game concepts](game-library.md) across the five families. Once an author chooses a concept, which obligations follow from that choice, and which decisions still belong to the game? Exercise both the smallest useful declaration and a game that changes one convention.

## Current verification priority

Pause library expansion to [test the adequacy of the contracts](game-library.md#test-adequacy-under-composition). Measure whether independent expectations detect a broken guarantee across families. Keep the [evidence and untested combinations](../audit/test-adequacy.md) visible alongside feature progress.

## Definition and evidence checks

Start each family at the declaration an author follows from a use site. Keep its meaning and game policy there. Let Strata derive the common operations, indexed lookups, prompts, rechecks and evidence implied by the selected contract. Wiring assembles the declarations once. Require a test where a second consumer uses the same concept without rebuilding its machinery.

Check both directions of a reference and follow an actual occurrence back to its declaration. Distinguish possible uses from executed actions, an action from its enclosing chain and the subject from the source of a projected property. Exercise unsuccessful and repeated projections as well as successful play. Reject invalid inputs before expensive downstream work and retain the reason. Measure reused and invalidated work separately before drawing throughput conclusions.

## Implementation order

1. **Ability lifecycle and timing.** Separate activation, allowance, scheduling, interruption and lifetime. Carry the source, authority, cause and occurrence through admission and resolution.
2. **Priority and resolution.** Configure who can act, what a pass means, when work resolves and how nested windows resume.
3. **Payment and commitment.** Support composable obligations, affordability, reservations, attribution and receipts. Preserve evidence for authorized compensation.
4. **Intervention and modification.** Reconsider applicable replacements, permissions, prevention and continuous contributions as their inputs change.
5. **Settlement and treatment.** Settle mandatory work to stability and retain distinct outcomes for suspension, failure, cancellation, expiration and terminal cleanup.

For each family, exercise a game-independent example. Check both behavior and recorded evidence, including rejection, projection, save/restore and deterministic replay. Consumer migrations and comparisons with the original headless game belong in the consuming project.

## Completion standard

[Semantic introspection](engine-design.md#9-require-semantic-introspection-of-public-declarations) is part of the authoring contract. Independent tools should discover public requirements, results and scope from the same definitions the game enforces. Preserve existing authoring calls and route dynamic questions through authorized checks.

Require every compatible combination to preserve semantic identity, scoped results, authority, evaluation time, causality, evidence and intervention across all five API surfaces. Keep observation and earning distinct from treatment, admission and priority. Explain any exclusion through an explicit contract or record it as an open gap.

**A feature should be considered mature when it has demonstrated usefulness beyond the example that motivated its implementation.** Use the [composition checks](../audit/design-tests.md#composition-checks-for-every-family) before closing each family. Record how often new behavior requires engine changes separately from throughput and corpus coverage.

[Engineering evidence](../progress.md)
