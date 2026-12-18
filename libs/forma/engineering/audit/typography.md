# Typography evidence and Quali migration audit

> Historical references to external game files and commands use the original sandbox layout.

[Milestone 3](../goal/typography.md) · [Progress](../progress.md) · [Layout work](layout-work.md)

## Composition checks · 16 December 2026

The [standard library](../../forma/standard/text/init.lua) receives the public
constructors. Its imports stay inside its own typography directory. The
runtime has no font roles, text node type, catalog, hint dictionary or special
case for a card. A measured visual and a painted layout both consume the
published measurement. The same layout drives hit projection and inspection.

| Case | Observed outcome |
| --- | --- |
| [Isolated standard factory](../../tests/features/text/public.lua) | A fresh typography library received only `F.layout`, `F.record`, `F.property` and `F.number`. The separate plot fixture shared a label advance across marker placement, picking and inspection. |
| [Independent author](../../tests/features/text/measurement.lua) | A public measured visual and standard label placed the following meter at x 15. Neither called a font again in 120 draws. |
| Wrapping and color | Narrowing 40 to 20 moved the following meter from y 11 to y 23 with no more annotation or font calls. Shortening the source moved it back. Recoloring left the solve count at one. |
| [Fragments](../../tests/features/text/rich.lua) | Main Phase split across two lines. Both rectangles shared an occurrence. The next occurrence differed. The enclosing action survived. Translation and 120 tooltip edits left one paint and one bake. |
| Mixed runs and icons | Styled AV retained the kerning pair. Larger text shared its baseline. A 5 × 5 live symbol occupied a 10 × 10 slot and moved together with its amount. The symbol drew 120 times. The prose baked once. |
| [Fitting and rollback](../../tests/features/text/ownership.lua) | A shared size changed back to the preferred candidate on a shorter caption. An unsupported child failed. A failed annotation restored the prior text, annotator and lines. Invalid colors, bindings and replacement inputs cannot change another mount. |
| [Population](../../tests/features/text/population.lua) | 120 initial measurements of text and one column layout. A second mount reused the first preparation. 14,400 warm Canvas replays, one stationary pick, zero new preparations, font calls or visual callbacks. A new phrase caused one measurement, one new flow, one bake and 119 reuses. The edited result matched a fresh mount. |
| [Native check](../../tests/native/runtime/typography.lua) | Native wrap count and first-line advance agreed. Both retained copies had the same positive count of green glyph pixels per line. A scaled inline icon painted the expected red pixel, hit its projected bounds and restored the host state. |

## Reproduce the Quali comparison

From `sandbox/forma` run `luajit engineering/audit/quali/run.lua`. This
optional probe (`quali/run.lua`) alone imports the neighboring checkout.
The adapter (`quali/typography.lua`) reads the existing
card manifest (`quali/content/cards/chunk_manifest.lua`),
Help vocabulary (`quali/ui/love/cards/text_layout/highlights/vocabulary.lua`),
highlight grammar (`quali/ui/love/cards/text_layout/highlights/terms.lua`)
and cost tokens (`quali/ui/love/cards/presentation/cost_tokens.lua`).

Both Lua and LuaJIT saw 413 card records with 786 abilities. 784 had plain
copy. Two used a lead and a list of options. The resulting 791 paragraphs
were compared at widths 96, 180 and 264 against Quali's
whole-word flow (`quali/ui/love/layout/text_flow.lua`) using the
same deterministic 12-unit font with six-unit advances and a one-unit gap.
**2,373 comparisons matched every line and measured height.** There were
538 annotation passes and 1,969 marked ranges including reuse across widths.
The cost fixture preserved separators, quantities and unknown copy and
selected resource frames 1–4 and discard frame 1. The probe uses stand-ins
for atlas drawing and checks their geometry and hover targets.

The inventory measures authored paragraphs. A shipping card may have
projected aliases, conditional copy, a different font, display resolution,
accessible reading treatment and less space. Whole-word parity gives no
guarantee of full-card pixel parity or agreement with every wrap policy.

Seven existing Quali suites passed 58 tests. Run from `quali` with
`luajit tests/run.lua --suite love_card_text_highlights --suite love_card_typography --suite love_full_inspector_cache --suite love_ability_subitem_hints --suite love_stack_text_layout --suite love_help_reference --suite love_help_reference_icons`.
They establish the original behavior independently of the Forma probe.

## What a migration must preserve

| Original owner and example | Forma coverage and next comparison |
| --- | --- |
| Ability hints (`quali/ui/love/hints/README.md`) and projection (`quali/ui/love/cards/full/region_projection.lua`) | Quali emphasizes Help matches, while ability, speed and cost sources carry deliberate meaning. Keep those sources and current offers in the adapter. Compare a blocked action, changing offers and a scrolling tooltip across fields. |
| Cost renderer (`quali/ui/love/cards/full/ability_cost_view.lua`) | Keep `25 Aura or 10 Energy`, `X HP / X Hp` and `N Discard` intact with the canonical atlas. Validate fallback when sprites are unavailable, literal pixel scale and the narrowest complete fit. |
| Options (`quali/ui/love/layout/option_list.lua`) | Volcanic Eruption has three choices. Peaceful Demand has two. The probe gives each its own paragraph and indent. Compare the real rails, inset scaling, hanging continuations and choice rectangles next. |
| Standard fit (`quali/ui/love/cards/text_layout/standard.lua`) and balanced fit (`quali/ui/love/cards/text_layout/balanced/init.lua`) | One font family can fit a group. Match card-wide spacing changes, title symbol reservation, manual editor geometry, readable floors and explicit overflow before retiring these policies. |
| Display capture (`quali/ui/love/cards/text_layout/display/capture.lua`) and native display text (`quali/ui/love/cards/text_layout/display/view.lua`) | Prepared runs supply positions directly. Compare native text at several zoom and DPI settings, pixel snapping, fallback glyphs, bionic reading and foreground masks before removing interception. |
| Stack (`quali/tests/suites/ui/stack/love_stack_text_layout.lua`) and Help (`quali/tests/suites/ui/hints/love_help_reference.lua`) | Test a second consumer outside cards. Preserve full occurrence titles, end-of-scroll reachability, annotation baselines, subtitles and the trailing status dot at narrow widths. |

Start a side-by-side pilot with a read-only inspector body. Use one detached
source, the current font book and real assets in both renderers. Compare line
and icon boxes, clipped hits, resolved subjects and native pixels before
enabling any action. Follow with options and mixed costs. Retire each old
measurement and paint path together only after its consumers use the same
published result. No shipping files or authored card records were changed.

## Performance sample

From `libs/forma`, run `luajit tools/profiles/typography.lua baked`
and substitute `live` or `edit`. The [profile](../../tools/profiles/typography.lua)
uses 120 distinct two-line labels and a command sink. Six fresh processes
ran live, baked, edit, edit, baked, live. Each row shows both observations.
Cold CPU includes mount and first draw. After 100 warmup frames each sample
is the per-frame CPU time in a batch of 40, over 25 batches. Edits alternate
two previously prepared strings on one visit.

| Mode | Cold ms | Median µs | p95 µs | Retained Lua KiB | Growth per 100 frames KiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| Live | 19.51 / 20.51 | 39.90 / 47.40 | 43.20 / 48.85 | 2602 / 2610 | 1.2 / 1.1 |
| Baked | 17.14 / 20.58 | 1.25 / 1.35 | 1.27 / 1.37 | 2704 / 2702 | 0 / 0 |
| One edit | 20.68 / 11.54 | 8.80 / 8.82 | 18.25 / 24.25 | 2697 / 2654 | 639 / 639 |

There were 240,000 live text prints, zero warm baked prints, and 2,000 prints
with 1,000 single-label edits. All modes made zero new font calls during
the timed batches. Retained heap is the change after full collection around
mount and first draw. Growth is Lua heap delta with collection suspended for
a separate 100 frames. Baked cases represent 411,840 additional texels.
The sink excludes graphics, driver and actual pixel memory. JIT compilation
and path elimination can dominate these timings. One interpreter-only baked
run measured 4.26 ms cold and 39.93 µs median. Use counts for regression gates.

Earlier the geometry path copied inspection fields on every solve.
An immutable plan with an on-demand detached report reduced measured edit
growth from about 979 to 639 KiB per 100 frames. First-use latency and
allocation during frequent edits remain costs to profile in the pilot.
