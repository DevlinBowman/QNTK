# Forma implementation evidence

[Current goal](goal/README.md) · [Composition tests](audit/design-tests.md)

## 16 December 2026 · Milestone 1 verified

All nine [acceptance cases](goal/first-milestone.md#acceptance-checks) passed
for both the [standard meter](../forma/standard/components/meter.lua) and a separately
authored [application copy](../tests/support/applications/meter.lua). Both use the
[public entry point](../forma.lua). The standard factory receives the constructors
before the entry point exports the meter. It needs no internal imports.

| Check | Observed result |
| --- | --- |
| [Headless suite](../tests/features/components/meter.lua) on Lua 5.5 and LuaJIT 2.1 | 18 passes per interpreter. The filled widths were 120 and 40, then 20 after the compact edit. Reuse, promotion, part patches, rejection and inspection preserved independent values. |
| [Replacement](../tests/support/applications/meter.lua) | Four ticks became two. A missing fraction input failed during specialization. |
| [Additional contracts](../tests/features/authoring/contracts.lua) | Scalar defaults, nested bindings, invalid and narrower ranges, malformed property tables and inherited bindings passed on both interpreters. |
| [LÖVE 11.5 native check](../tests/native/runtime/main.lua) | Both meters passed canvas pixel checks, translated drawing, direct host drawing, callback preservation and color, transform and canvas restoration on success and error. The process exited with status 0. |

The [recorder](../tests/support/graphics/recorder.lua) checks calls independently of
the native pixel samples. A follow-up example exposed a binding inherited
through a visual specialization that reset to the replacement's default.
[Composition](../forma/authoring/composition.lua) now retains that binding
while taking ordinary defaults from the replacement. The headless regression
checks 0.5 before and 0.75 after a parent write. The native run preceded this
authoring fix and exercised direct bindings. Graphics code did not change.

## 16 December 2026 · Milestone 2 verified

The [layout contract](goal/structural-layout.md) is implemented for fixed
visuals. [Standard row and column](../forma/standard/layout/linear.lua) and the
[application row, Readout and Spread](../tests/support/layouts.lua)
use only public constructors. No engine or Quali dependency was added.

- Lua and LuaJIT passed the 18 original meter checks, additional contracts,
  and all seven [layout suites](../tests/run.lua). The [matrix](../tests/features/layout/matrix.lua)
  covers both row implementations. Width 248 became 188 and x 168 became
  108 after coalesced edits. [Spread](../tests/features/layout/structure.lua) moved
  from 0/30/60 to 0/48/96. [Phase tests](../tests/features/layout/phases.lua)
  retained the previous geometry after ten rejected edits.
- [Pixel reuse](goal/baking.md) and [text regions](../tests/features/layout/regions.lua)
  preserve hover independently of current actions. The [performance report](audit/layout-work.md#measured-work-on-16-december-2026)
  records the stationary population, one-card edit, mixed animation, M1
  comparison, elapsed distributions, allocation costs and retained pixels.
- The [native check](../tests/native/runtime/layouts.lua) passed both meter definitions,
  live and baked rows, pixel boundaries before and after an edit, overlapping
  placement, retained text hit testing, and host state after a throwing sibling.
  LÖVE exited with status 0. Two later changes were verified headlessly.
  Bake eligibility now reuses the overflow decision until geometry changes,
  and a dimension bound to a defaulted scalar honors that value. The latter
  had reported 100 while measuring 160. Both interpreters passed the added
  regression. A separate 300-edit comparison of nested rows, widths, gaps
  and padding matched fresh mounts under LuaJIT.

## 16 December 2026 · Milestone 3

[Measured content and typography](goal/typography.md) passed the original
meter and layout suites and five new headless suites under Lua and LuaJIT.
The [evidence and migration audit](audit/typography.md) records the public
authoring examples, 120-card work counts, profiler and Quali corpus check.

The native LÖVE run exited successfully after verifying both earlier
milestones and native wrapping, colored glyphs, retained hits, a scaled
inline symbol and host restoration. Subsequent changes to group validation,
color-run reuse, clipping and detached plan reports were checked headlessly.
The Quali adapter lives only in the optional audit.

## 16 December 2026 · Milestone 4A

[Visit continuity and numeric transitions](goal/transitions.md) passed the
Lua and LuaJIT suites, a native LÖVE pixel check and a separate headless
Quali-on-Forma consumer. See the [acceptance report](audit/transitions.md)
for the application-authored definitions, failure paths, exact work counts,
timing correction and next experiments. With 120 independent cards, 120 idle
frames sampled zero transitions. Moving one card required 120 scheduled
samples and no new layout, text preparation or face painting.

## 16 December 2026 · Milestone 4B

[Animation and choreography](goal/playback.md) passed six suites with both
standard and independently written clips on Lua and LuaJIT. The native check
verified submission, overlapping holds, departure pixels and graphics state.
The [verification report](audit/playback.md) records reference timings,
the frame-boundary correction, card costs and the next compositing cases.

## Shared menus, input and asset experiments

The [Quali comparison](audit/conveniences.md) records the menu-height,
hover, popup and sprite-sharing probes and a failing original Battle
drop-identity assertion. These experiments use public Forma and isolated
host code. Packages and general gesture routing remain design proposals.

## Milestone 4C · Compositing and resource ownership

[Retained surfaces](goal/compositing.md) and [managed assets](goal/assets.md)
passed both headless interpreters and native LÖVE material and sprite checks.
The [verification report](audit/surfaces.md) compares a single group, separate
surfaces and a filtered group with a stepped child. The sandbox inspector
also passed a two-view replacement of Rope Tornado's art through its public
part. Native parity for that specific replacement remains a migration gate.

## Current limits

One root per UI, explicit keyed or static child membership, direct bindings and rectangular
regions. Fonts can be borrowed or managed. Caches bound entries rather than total bytes.
An embedded population change needs remounting. The current wrapping policy
uses word boundaries and explicit breaks. Complex shaping, arbitrary rotated
clips, slots, virtualization and input arbitration remain open. Projected
layers currently support translation and uniform scale. Shared state sources remain future work. Quali still owns its shipping typography and hint policies.

## Recording a result

For each exercised contract, link the definition and executable case. Record
the independent expectation, observed result, second consumer, failure path,
remaining limits and next discriminating test. For performance results include
the workload, measurement method and cost of retained and invalidated work.
Keep intended behavior in the [design](goal/engine-design.md).
