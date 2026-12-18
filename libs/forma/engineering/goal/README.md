# Current goal for Forma

[Project](../../README.md) · [Engine design](engine-design.md) · [Authoring](authoring.md) · [UI library](ui-library.md)

**Proposed design, 16 December 2026.** Keep decisions under discussion here.
Record executable results, limitations and changes to implementation in
[progress](../progress.md). The example API is open to revision.

## Decision before adding a capability

> What is the smallest capability that makes this interface possible? Can an author
> already express it through public definitions without teaching Forma about the application?

Write the use site first. Keep the existing component fixed while trying a new use.
Keep Forma fixed while trying a new component. If the composition fails, preserve the
smallest example and identify the missing guarantee.

| Observation | First place to look |
| --- | --- |
| A different look, arrangement or local policy is needed | Instance, style, layout or application definition |
| A working combination recurs with the same conventions | Optional prefab |
| Every author must repeat the same coordination to keep an invariant | Standard mechanism that owns the invariant |
| A valid composition takes too much code to express | Authoring API for the existing capability |
| Two consumers disagree about the same fact | Owner of that fact and its projections |
| A valid composition is too expensive | Measure the affected work, then optimize behind the public contract |
| No public combination can express the required distinction | Narrowest missing capability, with an independent second use |

Before replacing a path, identify its consumers and the legitimate differences they
need. Specify what can be retired. A new layer that leaves every old decision in place
has yet to demonstrate its purpose.

## Implementation order

1. **[Build a Forma component in Forma](first-milestone.md).** Wrap an ordinary LÖVE
   drawing function, compose a meter, specialize it and replace the bar. Compare
   two independent mounts and trace a live property change. Run the same checks
   on the bundled component and an application definition using only the public API.
2. **[Build layouts in Forma](structural-layout.md).** Compose two meters with
   ordered children. Author a row and an overlapping strip through the same public
   layout contract. Verify [work on unchanged and edited frames](../audit/layout-work.md)
   and [baked faces with live regions](baking.md)
   before adding measured text, slots and the [gallery entry](../audit/design-tests.md#1-specialize-an-entry).
3. **[Measured content and typography](typography.md).** Build typography with
   public contracts, verify retained work and compare against real Quali cases.
4. **[State and continuity](transitions.md).** Reorder keyed items, change a bound value, interrupt
   motion and remove an item. Establish which state follows the item and which expires.
   [Animation and choreography](playback.md) add timed and visible prerequisites.
   See the [motion and effects direction](motion.md) and the
   [Quali playback observations](../audit/motion.md) for the timing and rendering cases.
   [Retained surfaces and materials](compositing.md) and [asset catalogs](assets.md)
   cover a shared sprite, a borrowed resource and independently composited views.
   See the [4C results and migration boundary](../audit/surfaces.md).
5. **[Interaction and feedback](interaction.md).** Compare stable hit areas with
   contextual hover. Compose activation, focus, drag, scrolling and popups.
   Explain which input won and what happened to the other candidates.
6. **[Scoped prefab packages](packages.md).** Publish a shared menu, a collection
   and an inspector. Edit a family across mounted views, verify exceptions and
   replace one convention in a second application. Start with the
   [Quali measurements and executable examples](../audit/conveniences.md).

Use standalone fixtures for development. The Quali audits document external
consumer cases and the measurements that motivated the design. The order above describes the questions to answer. A thin
working example can cross several of them at once.

## Standard of evidence

For each family try a minimal example, an unfamiliar combination and a failure.
Exercise at least two consumers of the same fact. Change a relevant input during
an interaction, then an unrelated input. Check both observed behavior and the
explanation. Track application work eliminated separately from runtime cost.
See [composition tests](../audit/design-tests.md).
