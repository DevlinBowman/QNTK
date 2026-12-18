# Strata implementation and review

Apply the [normative implementation guide](engineering/goal/implementation-guide.md) to Strata and every game using it. Preserve declared identities, typed applications and ownership through compilation. Verify the relationships through public inspection alongside behavior.

Use the [current goal](engineering/goal/README.md) and [Chapter III](engineering/goal/engine-design.md#iii-expressive-completeness-and-composability) when changing a mechanic or migrating a game rule.

> **What is the irreducible logical capability that makes this behavior possible, and can Strata already express it without acquiring any knowledge of the game that requires it?**

Apply [Chapter IV](engineering/goal/engine-design.md#iv-ownership-throughout-the-lifetime-of-a-concept) whenever an owner changes. Check current and retained answers through the authorized API. Update the [ownership audit](engineering/audit/ownership.md) and run its inventory check. A working execution path alone cannot close an owner.

Try the existing public API first. Keep content in the game, game policy in its rulebook and reusable capabilities in Strata. Before adding an engine path, show the smallest failing composition and identify the missing guarantee. Distinguish defects, authoring friction and measured performance limits from gaps in expressive power.

Apply the [composition checks](engineering/audit/design-tests.md#composition-checks-for-every-family) to each family. Verify an unfamiliar combination, including scoped results, authority, value timing and causal history. Record evidence and remaining gaps in [engineering progress](engineering/progress.md). Keep the approved chapters separate from implementation status.
