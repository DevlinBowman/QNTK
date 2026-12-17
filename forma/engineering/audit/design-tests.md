# What Forma must prove

> Historical references to external game files and commands use the original sandbox layout.

[Current goal](../goal/README.md) · [Engine design](../goal/engine-design.md) · [Evidence](../progress.md)

Start with the [meter acceptance checks](../goal/first-milestone.md#acceptance-checks).
They cover public API parity, instance isolation, replacement, inspection and
native drawing. Next use the [layout work matrix](layout-work.md#milestone-2-acceptance-matrix)
for ordered siblings, local placement and invalidation. The
[typography checks](typography.md) extend this to intrinsic height, embedded
visits, interaction fragments and the separate Quali adapter.
The [4A report](transitions.md) covers the reorder and interruption case
through removal and key reuse. Retained departure artwork remains open.
Numbers below are fixture inputs.

## Composition checks for every family

Start at a public declaration. Identify the owner, the consumer, the lifetime of
the answer and the author decision that should change it. Exercise an independent
consumer, an interruption and an invalid combination. Hold the mechanism fixed
while changing one convention. Verify the observable result against an expectation
written independently of the implementation. Check that inspection explains it.

## 1. Specialize an entry

Use the [gallery declarations](../goal/authoring.md#compose-an-entry). Mount an Entry and a
CompactEntry for the same artist. Give only the compact one a trailing button.

- The first portrait measures 64 units across and the second 32. The empty slot
  contributes neither width nor gap. Changing the compact caption leaves the base intact.
- Hovering one entry leaves the other neutral unless a link explicitly joins them.
  Activating Favorite emits once with the artist ID and leaves row selection alone.
- Override the size with a string. Expect a diagnostic naming the part, supplied
  value and required type before drawing. Remove a required part and verify that
  the diagnostic identifies the retained consumer.
- Generate the same children as a Lua array. Verify positional and array forms
  give the same child order and public part names. Reject mixed forms, duplicate
  part names and positional content on Entry, which has no default slot.
- Extend a declaration with a new caption style. Preserve its subject binding.
  Change the portrait size back to its declared default with `F.reset` and
  check that the compact definition still resolves to 32.
- Reuse the definition in a narrow sidebar. Change only available width. Check
  wrapping, measured height and the resulting position of the following row.

## 2. Arrange once and use the answer twice

Put a rotated, clipped custom visual in a scrolling grid. Choose points inside
its visible shape, inside the transformed bounds but outside the shape, and
inside the shape beyond the clip. Only the first can activate it. Inspect the
local coordinates, chosen shape, clip and losing candidates.

Repeat with a custom fan layout. Draw a second sibling after a visual that
changes its shader, color, scissor and transform. Verify the sibling's graphics
state against an isolated draw. Keep the same interaction declarations.

## 3. Reorder and interrupt motion

Begin with keys A, B, C. Focus B. Reorder to C, A, B. Verify B retains its visit
and focus. Start B moving from x = 0 to x = 100 over one second using linear
interpolation. At half a second retarget to x = 20. The next motion starts at
x = 50. Compare a hit following that pose with one deliberately fixed to layout.

Remove B during capture and reinsert the key before the departure finishes.
Expect one cancellation. Release must never activate the new B. Advance the
old clock past completion and check that the new visit remains mounted.

## 4. Arbitrate a gesture

Place an activatable item with horizontal drag inside a vertical scroller.
For this fixture a six-unit threshold and the dominant displacement axis
determine the winner. An exact tie goes to scrolling.

| Input after press | Expected terminal result |
| --- | --- |
| Release inside at displacement (2, 1) | One activation |
| Move (9, 2), then release outside | Drag owns release, no activation |
| Move (2, 9), then reverse direction | Scroll retains the stream |
| Move (6, 6) | Scroll under the declared tie policy |
| Remove the captured item, then release | One cancellation and no replacement target |

Reverse registration order. Preserve outcomes. Remove the tie policy and
require an explanation of the unresolved claim. Inspect the winner and reason
without consuming any input. Invoke the same activation by keyboard and gamepad.

## 5. Separate representation from authority

Adapt the Quali thumbnail cases (`quali/tests/suites/ui/stack/love_stack_thumbnail_input.lua`)
to detached fixtures. Two units occupy one Spot. Only one is pictured. A
thumbnail identifies exactly that unit. A floor-only choice cannot accept the
thumbnail. Remove the pictured unit between press and release. No neighbor or
floor may take its place. Retained public history can still be inspected.

Repeat in a palette editor with two swatches of equal color and distinct IDs.
Remove the selected swatch during a drag. Equal appearance must never transfer
the gesture to the other swatch. Check which guarantees survive unchanged.

## 6. Change a prefab and account for work

Use the gallery as a browser. Move its inspector, replace the search control
and supply a different item renderer. Preserve scroll bounds and item identity.
Record any internal bookkeeping the second author had to reproduce.

On a large virtual list measure initial layout, an unchanged frame, one changed
visible caption, a hover color change and a viewport resize. Count measurements,
arrangements, hit queries and retained visits separately. A color-only change
should require no text measurement. Record the population and actual work before
making a performance claim.
