# QNTK · Current direction

**Developers describe their game. QNTK assembles the environment that runs it.** The immediate goal is to preserve what the author meant all the way through a decision, a consequence and a recovered match.

Start here when picking up work across libraries. This directory lives in the QNTK checkout. It contains no independent project, runtime state or generated inventory.

1. Read [Goals and values](goals.md) for the outcome and the decisions we protect.
2. Use [Declarative authoring and project design](declarative-authoring.md) when organizing a game or reviewing what a developer must learn, write and maintain.
3. Pick the first unresolved guarantee in [Work and acceptance](work.md). Check neighboring work and use the smallest failing combination you can demonstrate.
4. Read [Evidence](evidence.md) before repeating a test or claiming a fix. Record the behavior observed, its scope and the next unproven case.

[Framework intent](../INTENT.md) and the [Strata implementation guide](../strata/engineering/goal/implementation-guide.md) govern design. [Architecture](../docs/architecture.md), [identity](../docs/identity.md) and [authoring](../docs/authoring.md) describe the public boundaries. Keep detailed implementation evidence with the responsible library. Link to it here. If the implementation and the intent disagree, record the gap.

## Where to resume

**17 December 2026** · [Case 13](evidence.md#overlapping-movement-choices) verifies that two pieces can share movement definitions and retain the exact application through recovery. The next [open question](work.md) follows a declared value through a named cost, a modifier and a later effect. Build on the existing [named references](evidence.md#named-inputs-in-composed-actions) and [bound scalar inputs](evidence.md#bound-scalar-inputs).

## How to keep this useful

- Keep one row per unresolved guarantee. State the owner, the smallest counterexample, and the observation that closes it. Split partially proven claims.
- Preserve the difference between a product decision, an observed defect, an implementation proposal and an untested question. Date evidence and say which checkout or command it covers.
- When work changes direction, update the current recommendation and its reason. Move resolved examples into evidence. Leave superseded implementation details in version history.
- Before taking on a feature, identify which existing declaration or occurrence supplies its facts. Give a new mechanism a concrete failing example first.
