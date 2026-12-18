# Layout work and acceptance cases

> Historical references to external game files and commands use the original sandbox layout.

[Milestone 2](../goal/structural-layout.md) · [Composition tests](design-tests.md) · [Implementation evidence](../progress.md)

## What Quali already paid for

The Quali performance dossier (`quali/docs/reports/performance-architecture-dossier.md`)
reports separate headless comparisons. They establish where to look. They
cannot predict Forma frame times or isolate the speedup from a single change.

| Quali observation | Consequence for the layout API |
| --- | --- |
| In the 2,500-card fixture, rebuilding the visible Decks hierarchy took 0.452 ms of a 2.252 ms warm draw. Filtering took about 0.015 ms. | Publish ordered children and lookup once. A second consumer should not reconstruct structure from paint output. |
| In the stationary Battle inspector, four hand fan builds and one compact text fit per frame fell to zero after retaining preparation. | Give each layout a local origin. Keep measurement and placement available to painting, motion and inspection. |
| The shared presentation pass moved idle Collection from 4.54 to 1.26 ms per frame and Illustrated Battle from 3.57 to 3.50. | Measure several workloads. A faster collection says little about a sprite-heavy scene. |
| Fewer native font fits in a later Battle fixture showed no clear CPU improvement. | Record actual elapsed cost alongside work counts. Distinguish retained measurement from retained drawing. |

The same pattern appears in several forms. Hand layout (`quali/ui/love/hand/layout.lua`)
enumerates every option affecting its cached fan. Decks publication (`quali/ui/love/screens/decks/hierarchy_publication.lua`)
compares descriptions of visible structures. Virtual rows (`quali/ui/love/cards/collections/virtual_window_retention.lua`)
track window inputs and offset revisions. These owners legitimately need
different inputs. Repeating the bookkeeping in every application layout is
the part Forma can remove.

Label metrics (`quali/ui/love/render/fitted_line_metrics.lua`)
keep font and extent separate from color and position. The inspector test (`quali/tests/suites/ui/cards/love_full_inspector_cache.lua`)
reuses a printed Card while updating the current action. A cached face,
a measured size and an interaction binding have different lifetimes.

## Reproduce the observations

The Quali sandbox recorded these headless operation counts on 16 December
2026 using `sandbox/forma/engineering/audit/quali-layout-probe.lua`.
That probe reads Quali's hand layout, virtual rows and instrumentation.
The standalone Forma probe below measures a separate part of the work.

- Five cards, two requests in each of 120 frames. At a fixed origin there
  was 1 build and 239 hits. Moving the origin by one unit per frame produced
  120 builds and 120 hits. Absolute placement is a genuine input to this
  implementation. Relative geometry need not change with it.
- With 300 and 30,000 items, the same 220 × 100 viewport requested 8 item
  measurements on first use, 8 while settling row heights and 0 once stable.
  Scrolling by two units requested 8 again while indices 1–8 remained visible
  or overscanned. At scroll 160, the window requested 12 for indices 7–18.
  These are calls to a supplied callback. A production caller may already
  have retained its expensive metrics. No timing or font work is inferred.

Run `luajit tools/profiles/visual_context.lua` from `libs/forma`.
The [Forma probe](../../tools/profiles/visual_context.lua) replaced the meter's bar through
the public API and observed 120 distinct context tables across 120 unchanged
draws in milestone 1. It keeps the tables alive to count identities. This
cannot measure normal garbage collection or prove a bottleneck. Preserve
the isolation of custom draws when considering reuse.

## What the runtime owns

Store the prepared result with the mounted visit. A fresh frame, another
query or another consumer does not by itself make that result stale.

| Retained result | Inputs that can change the answer |
| --- | --- |
| Structure and part lookup | Membership, order, slot occupancy, replacement |
| Measurement | Relevant size constraints, measurement property reads, child metrics, font and resource revisions |
| Local placement | Actual content box, ordered sizes, layout property reads and measurement plan |
| Projection and clip | Parent projection, local origin, motion pose, viewport and clip policy |
| Paint | Current visual inputs, resource revisions and presented pose |
| Interaction | Current binding, authority, scope, hit shape and selected pose |

Track reads while evaluating each phase. A callback can branch on properties,
so replace its dependency set after successful reevaluation. Bound values
propagate to consumers through their existing owner. Coalesce writes up to
the next observable read. Equal writes do no work. An external mutable input
needs an explicit revision or conservative invalidation.

A dirty descendant can require a local solve. Stop upward measurement work
when the size seen by its parent is unchanged. Still publish changed internal
placements or a changed line-break plan. A moved ancestor changes projection,
leaving descendant measurement intact. A paint callback still runs when the
host asks it to draw unless a separate, explicit retained-pixel policy applies.

Retain one current geometry result per visit as a starting point. Release old
results on retirement once no retained presentation needs them. Bound additional
metric variants. Record live visits and retained bytes separately from temporary
allocations. Expose detailed inspection on demand. Avoid a per-frame deep
comparison, full-tree dirty scan or detached debug copy just to prove nothing changed.

## Milestone 2 acceptance matrix

The [headless suite](../../tests/run.lua) exercises the same fixtures against the standard
row and an independently authored row. Count callback executions independently
of framework instrumentation. Compare actual placements with explicit expected
values and a fresh mount after each relevant edit.

| Change | Geometry result | Work to check |
| --- | --- | --- |
| Cold Readout, repeated bounds reads, then draw | 248 × 12, second child at (168, 0) | One row measurement and arrangement. Inspection and paint reuse them. |
| 120 unchanged frames | Same local rectangles and visits | Zero additional structure builds, measure or arrange calls. Count paints and context allocations separately. |
| Set reserve to 0.25, then set it again | Compact fill becomes 20 of 80 | No structural or geometry work. Equal write causes no new invalidation. |
| Change first width to 120 then 100 before reading | 188 × 12, second origin at 108 | One coalesced row solve. Reuse the second meter's size. |
| Change only the gap from 8 to 12 on the original row | 252 × 12, second origin at 172 | Recompute row size and placement with zero child remeasurement. |
| Translate the root once per frame | Root-local geometry stays fixed. Drawn position follows the host. | Zero local solves. Check transform restoration after a throwing sibling. |
| Nest two Readouts | Both export a local main and reserveBar | An edit in one leaves the other's local solve count unchanged. No path or scope collisions. |
| Spread at widths 140 and 200 | Origins 0/30/60 then 0/48/96 | Reuse fixed child metrics. Count arrangement independently of measurement. |
| Empty, singleton and too-narrow Spread | Zero content, origin zero, then overlap with explicit overflow | Finite geometry. No phantom gap or division by zero. |
| Missing or duplicate placement, invalid size, mixed children or duplicate public names | Diagnostic includes the owning path and phase | Reject before publishing a partial result. A repaired input can be solved again. |

For each run report population, cold and warm counts, size of the affected
branch, elapsed time distribution and allocation method. Compare with an
unmodified baseline in alternating runs. Do not infer GPU savings from a Lua
fixture. Keep the [nine meter cases](../goal/first-milestone.md#acceptance-checks)
passing throughout.

## Measured work on 16 December 2026

The [matrix](../../tests/features/layout/matrix.lua) passed with both row definitions.
Cold Readout used six visits, one measurement and one arrangement. Two
contexts served 242 paints through the initial and 120 unchanged draws.
The unchanged [single-meter probe](../../tools/profiles/visual_context.lua) now observes
one context in 120 draws. A width edit resized four visits and a gap edit
resized two. Both preserved the second meter and its visual. Nested Readouts
ran the edited row and the enclosing column, leaving the other row untouched.

| Workload | Cold work | Subsequent work |
| --- | --- | --- |
| [120 card fixtures](../../tests/features/layout/population.lua), 361 visits | 120 card measures, arrangements and paints, one column layout, two pointer searches | 120 frames with 14,400 equal writes, 14,400 Canvas reuses and zero extra layout, paint callbacks or searches. One changed word then caused one bake, one search and 119 reuses. |
| [Loop between static layers](../../tests/features/layout/animation.lua) | One solve, two bakes and one loop draw | 119 more loop draws and 238 reuses. No new solves, bakes or stationary pointer searches. |
| [Two moving faces](../../tests/features/layout/baking.lua) | Two Canvases | 240 reuses. A bound edit changed one face. Resizing it replaced one Canvas. Changing DPI replaced both. Remount released all. |

### Timing and heap comparison

Run `luajit tools/profiles/layout.lua` from `libs/forma`.
An optional first argument points to an unmodified milestone 1 directory
containing `forma.lua` and `forma/`. The [profile](../../tools/profiles/layout.lua)
ran in four separate LuaJIT processes in M1, M2, M2, M1 order. Both manual
paths mounted the same two meters separately with host translation. Only
M2 supports the remaining fixtures. Each pair of results is in run order.

| Workload | Median µs/frame | p95 µs/frame | Retained Lua KiB | Growth over 1,000 frames, KiB |
| --- | ---: | ---: | ---: | ---: |
| M1 manual | 0.305 / 0.355 | 0.445 / 0.465 | 2.2 / 2.7 | 312.5 / 312.5 |
| M2 manual | 0.575 / 0.390 | 1.635 / 0.730 | 11.1 / 11.1 | 0 / 0 |
| One Readout | 0.310 / 0.610 | 0.915 / 0.870 | 18.7 / 16.2 | 0 / 0 |
| Readout alternating gap | 5.530 / 5.795 | 7.660 / 7.065 | 18.8 / 16.2 | 5688.4 / 5688.0 |
| 120 live Readouts | 105.550 / 87.735 | 107.975 / 121.460 | 1821 / 1845 | 0 / 0 |
| 120 individually baked Readouts | 27.740 / 27.905 | 28.820 / 30.470 | 2015 / 2021 | 0 / 0 |
| One baked column of 120 plus one live meter | 0.710 / 0.775 | 0.830 / 0.880 | 1955 / 1954 | 0 / 1.4 |

After 200 warmup frames, `os.clock()` measured 25 batches of 200 frames.
Times are percentiles of batch averages. Retained heap uses the difference
after full collections around mount and first draw. Growth uses
`collectgarbage("count")` with collection suspended for a separate 1,000
frames. This includes LuaJIT noise and excludes GPU storage. Both baked
populations covered 357,120 texels at scale 1. The sink models graphics
calls without native drawing, font fitting, driver work or actual animation.

The 721-visit column ran 121 layout pairs cold. The 724-visit mixed case
ran 122. Neither repeated layout in 6,200 warm frames. The plain column ran
1,488,000 warm visual callbacks, the individually baked column zero and
the mixed screen 6,200. The alternating gap case ran 6,199 additional
layout pairs because the first warm write matched the cold value.

Two tiny manual mounts used more CPU and retained memory in M2 despite
eliminating measurable steady allocation. Changing geometry every frame
also allocates substantially. Use a live visual for motion within fixed
bounds. Treat timing as local evidence. The acceptance gates check exact
work and output, with no machine-specific timing threshold.

## Follow-on stress cases

- Change a caption without changing its fitted size, then force wrapping.
  Only the latter should require repositioning following rows. Exercise a
  different font revision and a color-only edit independently.
- Revisit the virtual browser cases (`quali/tests/suites/ui/decks/love_virtual_card_browser.lua`).
  A regular layout visits its direct children. A virtual collection must first
  supply only the visible range, overscan and explicitly retained items.
  Count measure requests and actual metric misses separately. Exercise an
  unusually tall first item, a distant jump and a two-unit scroll.
- Compare hover, focus, motion and a live action change on unchanged geometry.
  A previous drawing must never authorize a stale action. Confirm that a clip
  or transformed hit can be explained without running layout again.
