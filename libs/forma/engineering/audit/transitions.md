# 4A verification and handoff · 16 December 2026

> Historical references to external game files and commands use the original sandbox layout.

[Public contract](../goal/transitions.md) · [Playback proposal](../goal/motion.md) · [Quali reference](motion.md)

## What passed

Run `lua tests/run.lua` and `luajit tests/run.lua` from `libs/forma`.
Both passed the original contracts, meter, layout and typography cases
plus four new suites. [Application definitions](../../tests/support/applications/motion.lua)
require only `forma`. The bundled layer and transition and the independent
versions share the same assertions.

| Case | Independent expectation and observation |
| --- | --- |
| [Retarget](../../tests/features/motion/transitions.lua) | At 0.5 s on a linear 0 → 100 run, destination 20 starts at 50. Its next midpoint is 35. Repeating a destination preserves elapsed time. A sampled meter updates its bound bar without layout. |
| [Failure and recovery](../../tests/features/motion/transitions.lua) | Invalid duration, range, binding ownership, reentrant write and failed multi-property samples reject. The previous samples and elapsed time survive. Zero duration snaps. Cancel freezes. Settle reaches the destination. |
| [Continuity](../../tests/features/motion/continuity.lua) | Reordering A B C to C A B retains B's selected child, focus, capture, progress and Canvas. Removal releases one surface and cancels one run. Reusing B starts fresh. Releasing the old claim cannot end the new one. |
| [Membership failure](../../tests/features/motion/continuity.lua) | A duplicate, missing key, changed declaration or throwing arrangement preserves the old visits. A trial sees the previously published child. Repeated add/remove cycles detach consumers of a parent binding. |
| [Geometry](../../tests/features/motion/projection.lua) | Nested translation and scale place a 10 × 8 tile at (19, 9) with extent 30 × 24. Clipped hits, fixed hits, suppressed hits and zero scale follow the intended policy. Changing layout gap solves geometry. A rejected arrangement restores the previous sample. |
| [Native pixels](../../tests/native/runtime/motion.lua) | One self-exiting LÖVE run passed the earlier suites and both motion implementations. The test reads translated and scaled pixels, checks retargeting, hit policies and host state, and counts two bakes and four reuses per definition. Later binding cleanup and membership validation changes were checked headlessly. |
| Quali consumer (`quali-on-forma/tests/motion.lua`) | In the separate headless inspector, Rope Tornado moved 50 units and retargeted to 20. A highlighted word kept its owner, occurrence and detached hint. Changing one sprite frame produced one additional paint and bake, zero additional geometry solves and zero text work. |

From `sandbox/quali-on-forma`, run `sh prepare.sh` if needed, then
`lua tests/run.lua` or `luajit tests/run.lua`. Both passed. The native
Forma check uses a small tile. The new moving Quali case uses fixture
graphics. The shipping UI did not change.

## Work counts

[Population test](../../tests/features/motion/population.lua) uses 120 keyed,
independently baked labels. A graphics recorder, a counting Font and
an application sampler check the runtime counters.

| Work | 120 idle frames | 120 frames moving one card |
| --- | ---: | ---: |
| Equal property writes | 14,400 | 120 |
| Scheduled samples | 0 | 120 |
| Calls into custom interpolation | 0 | 119 |
| Additional layout solves, measures and arrangements | 0 | 0 |
| Additional font calls, text preparation, paints or bakes | 0 | 0 |
| Canvas submissions | 14,400 | 14,400 |

The exact endpoint is owned by the runtime. A naive sum of 120 steps of
1/120 s stopped at 0.99999999999999889 and required another frame.
Compensated accumulation now retires the run on step 120 on both Lua
interpreters. The next advance returns zero. Releasing the 120 surfaces
leaves zero retained texels.

Run `luajit tools/profiles/motion.lua` for the
[isolated profile](../../tools/profiles/motion.lua). These are local microseconds per
frame, p50 / p95 of 40 batches of 100 frames after 100 warmups. A graphics
sink counts submissions. These readings exclude GPU and driver cost.

| Active properties | Advance alone | Advance plus draw | Samples per 4,000 frames |
| ---: | ---: | ---: | ---: |
| 0 | 0.01 / 0.07 | 41.60 / 96.84 | 0 |
| 1 | 0.01 / 0.07 | 44.25 / 113.18 | 4,000 |
| 120 | 8.02 / 25.19 | 89.42 / 169.10 | 480,000 |

The two smallest timings are near the measurement floor. Use counts for
regression checks. Every draw batch submitted 480,000 surfaces. Independent
motion keeps scheduling proportional to active properties, while traversal
and compositing still scale with visible layers. The retained layout and
baked typography profiles also reported zero warm paints and zero warm
glyph submissions respectively for their static populations.

## What changed and why

- A numeric destination and a sample can differ. The binding source owns
  one run. Existing consumers still determine when layout and paint change.
- Moving a baked child previously required changing placement or adding
  a host transform with separately maintained hit geometry. A projected
  layout now supplies both paths. It splits the enclosing bake so movement
  cannot force an ancestor recapture.
- A key belongs to one layout. A retired visit loses its attached resources
  and binding references. Retention of departing pixels needs a separate
  visual lifetime. Do not extend the retired visit's input authority.

## First cases for the next batch

1. Hold the current transition and property APIs fixed. Try a finite clip
   with a marker in public Lua. Compare Basic Strike's 499, 500 and 650 ms
   reference cases with a badge that releases a sound and glow on arrival.
   Verify clock changes, cancellation and duplicate draws.
2. Test an acknowledged empty hand gap and a loading cover. A failed draw
   or offscreen capture cannot advance either. Introduce frame receipts only
   where the current public draw boundary cannot prove presentation.
3. Keep a departing visual alive while immediately reusing its old key.
   Check that the new visit cannot receive old cues, capture or completion.
4. For 4C, compare a single static group against 120 separate surfaces before
   choosing a compositing policy. Include peak memory, changed regions,
   clip boundaries and animation inside a filtered subtree.
