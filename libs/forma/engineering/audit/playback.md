# 4B verification and handoff · 16 December 2026

> Historical references to external game files and commands use the original sandbox layout.

[Public contract](../goal/playback.md) · [Quali reference](motion.md) · [4A baseline](transitions.md)

## What passed

From `libs/forma`, run `lua tests/run.lua` and `luajit tests/run.lua`.
Both passed the original suites and six playback suites. Each playback suite
runs with [standard](../../forma/standard/playback/library.lua) and
[independent application](../../tests/support/applications/playback.lua) definitions.
Both use the same public player. The standard library imports only its own
playback modules. The player uses the same property schema and invalidation
path as ordinary edits through the [lease](../../forma/runtime/presentation/lease.lua).

| Case | Observable check |
| --- | --- |
| [Basic Strike](../../tests/features/playback/strike.lua) | Canonical sheet, contact and feedback duration. Separate target lanes, exact occurrence, duplicate host delivery, zero rate, changed rates, skipped clips and two receivers. |
| [Badge and notifications](../../tests/features/playback/groups.lua) | A specialized entrance releases a glow before finishing. Time-zero cues, order, overlapping slots, same-slot remainder, stagger, cancellation and settlement. |
| [Cover and hand gap](../../tests/features/playback/gates.lua) | Both readiness orders, abort, reduced motion, two holds, blocked time, stale and duplicate acknowledgements, offscreen and failed draws, zero scale, viewport and ancestor clips. |
| [Retained departure](../../tests/features/playback/departure.lua) | Removal cancels old input capture and waits. The original green texture moves under its own identity. A red replacement with the same key alone wins hits. The host releases the transferred Canvas. |
| [Contracts](../../tests/features/playback/contracts.lua) | Invalid specialization, times, cycles, missing source, concurrent writers, binding and transition conflicts, unbounded joins, invalid and impure samples, final stepped endpoint, reset and remount. |
| [Population](../../tests/features/playback/population.lua) | Recorded draws and counting Font agree with the work counters. Cancel arbitrary sleepers and wake only the remaining due nodes. |

The approved [native LÖVE run](../../tests/native/runtime/playback.lua) passed real
red and green pixels, a transparent gap, independent holds, window versus
Canvas submission and host target, transform and color restoration. It exited
with status zero. Later host-clock precision and admission changes were
verified headlessly.

## Compare the two clocks

`luajit engineering/audit/quali/motion.lua` exercised the existing Battle and
route controllers. The new fixture reads the same presentation data. Quali
owns the amount, game outcome and subject authorization. Forma measures
when two already-authorized reactions can start.

| Host steps | Flow | Target frame | Impact progress |
| --- | ---: | ---: | ---: |
| 499 ms | 1× | 2 | Waiting |
| 499 + 1 ms | 1× | 3 | 0% |
| 650 ms | 1× | 3 | 32.61% |
| 650 ms | 2× | 3 | 65.22% |
| 500 + 150 ms | 2× | 3 | 65.22% |

A marker is relative to a particular invocation. A late update carries the
150 ms after contact to the receiver. The rate applies there. A submitted
pose has different evidence requirements. A draw receipt can release only
the waits captured in that draw. A route result can be latched beforehand.
Reduced motion preserves both gates. Explicit settlement bypasses them.

An extra timing probe exposed missed boundaries at decimal and film rates.
Computing a loop's start plus its local frame offset rounded some deadlines
past the host sum. The player now counts integer steps across cycles and
compares deadlines at the host clock's floating-point resolution. Tests
start at 15 seconds and advance 1,000 consecutive frames for each of
1/30, 1/24, 0.1, 0.2 and 0.07 seconds. Both definitions and both interpreters
passed. The 499 ms check still leaves the contact pending.

## Work budget

The headless population has 120 independent 30 × 12 baked labels and a
10 × 8 sprite. The recorder retains 43,280 texels across 121 surfaces.
That would be 173,120 bytes of RGBA8 payload at 1× before driver overhead.
The numbers below exclude admission, the initial draw and release.

| 120 updates and draws | Idle | One moving card | One looping sprite |
| --- | ---: | ---: | ---: |
| Due samples | 0 | 120 | 4 |
| Changed fields | 0 | 120 | 4 |
| New layout, measurement, arrangement or text preparation | 0 | 0 | 0 |
| New paints and captures | 0 | 0 | 4 |
| Canvas submissions | 14,520 | 14,520 | 14,520 |
| New textures | 0 | 0 | 0 |

The initial draw plus these three intervals submitted 43,681 Canvases.
Repeated draws still cost one composite per visible surface. No additional
work was observed in a paused sprite over 120 ticks. With 120 distinct
sleepers and 60 cancelled out of order, the next second woke only one.
Jumping 100.5 seconds sampled the current loop pose without replaying skipped
images. These are operation counts. GPU time and actual VRAM are unmeasured.

In `sandbox/quali-on-forma`, both Lua and LuaJIT passed `tests/run.lua` with
the prepared fixtures. They covered 24 faces, 184 highlighted fragments,
36 inline icons and 2,880 idle draws. The independent 120-card case retained
8,208,176 texels, issued 14,400 idle card draws and repainted one changed
sprite. Rope Tornado (`quali-on-forma/tests/motion.lua`) combined a
4A horizontal transition with a user clip and a marker-released scale tween.
The original keyword occurrence followed the moving pose. No additional
face capture, text work or layout was required.

## Next discriminating cases for 4C

1. Compare one retained static group against 120 individual surfaces. Count
   unchanged composites, peak texture bytes and recapture area when a single
   sprite changes. Preserve live keyword geometry and draw order.
2. Use a moving inspector card and a filtered menu. Check isolation, nested
   effects, two uses of one shader, padding, DPI, clipping and premultiplied
   alpha. A throwing draw must restore native state. A missing shader must
   preserve timing and input behavior.
3. Test a departure assembled from separate art, chrome and lettering layers.
   Today the host transfers one settled bake and explicitly releases it.
   Compare retaining multiple layers with a single frozen composite before
   choosing a default. Also define how the host proves final submission when
   it renders the entire UI through an intermediate target.

The sandbox leaves shipping Quali and Strata unchanged. Porting the Battle
controllers, route policy and the materials themselves remains separate work.
