# 4C verification and replacement trial

> Historical references to external game files and commands use the original sandbox layout.

[Materials](../goal/compositing.md) · [Asset operations](../goal/assets.md) · [4B baseline](playback.md)

## What passed

Run `lua tests/run.lua` and `luajit tests/run.lua` in `libs/forma`.
The earlier suites and 4C checks passed in both interpreters. The
[application visual and material](../../tests/support/applications/surfaces.lua)
use only `require("forma")` and LÖVE calls. The standard implementations
use the same public resource lookup, measurement, drawing and surface hooks.
The runtime owns retained targets, scoped graphics restoration, publication
and visit retirement. It contains no asset names, GLSL, frame selection or
Quali rules.

| Proof | Observed result |
| --- | --- |
| [Resource clients](../../tests/features/surfaces/resources.lua) | Two independently animated uses of the canonical Rope Tornado sheet shared one image and one Quad for the first frame. The next distinct frame added one Quad. The last client released the Quads before the image. |
| [Contracts](../../tests/features/surfaces/contracts.lua) | Duplicate declarations, malformed frames, incomplete uniform sets and incompatible use failed. A pinned host borrow kept its previous revision. A failed measure kept its previous source. A subtree override reached a later insertion, restored the original image and left its sibling clean. A sound borrow never triggered playback. |
| [Material clients](../../tests/features/surfaces/materials.lua) | Two users rebound one shader independently. Movement and uniform changes reused the same source. A changed inner effect rebuilt its parent. An explicitly live child forced group capture until removal. A failed painter and a failed mapping restored state. |
| [Native LÖVE pixels](../../tests/native/runtime/surfaces.lua) | At 1× and 2×, an opaque green tile, a half-alpha red tile, a nested red/green mix and an unaffected red sibling matched expected pixels. A clipped two-frame sprite used actual ImageData and Quads. A throwing surface restored host target, transform, color, scissor, Shader and blend mode. A padded departure retained its filtered pixels after Shader release. |

The native process exited successfully. Native fixtures prove LÖVE behavior
for those cases. Later inspection counters, pointer-cache optimization and
subtree routing were checked headlessly. Audio playback, actual GPU memory
and timings on target hardware are unmeasured.

## Work budget

[Population case](../../tests/features/surfaces/population.lua) uses 120 tiles of
10 × 8 logical units at 1×. The graphics recorder counts submissions
independently of the UI counters. The first draw is excluded below.

| Boundary | Retained texels | Estimated RGBA8 bytes | Composites in 120 idle draws | Paints after changing one tile | Captures for that edit |
| --- | ---: | ---: | ---: | ---: | ---: |
| One group | 9,600 | 38,400 | 120 | 120 | 1 |
| Separate tiles | 9,600 | 38,400 | 14,400 | 1 | 1 |

Both cases required zero idle paints, captures or additional solves. A
group spans 1,200 × 8 texels. A tile spans 10 × 8. One recapture can
therefore represent very different work. The two cases retain the same
pixel count because this fixture has no padding or gaps. Real groups may
include substantial transparent area.

For a filtered group with 120 independent inner sprite bakes, one sprite
advanced four times in 120 updates. Forma performed four sprite paints,
four sprite captures and four group captures without more measurement.
It submitted 120 final composites and 480 inner composites. One compatible
Image and four Quads served every visit. The two levels retained 19,200
texels (76,800 estimated RGBA8 bytes). Freezing the departure briefly
raised that to 28,800 texels (115,200 bytes). The ghost then needed only
the transferred snapshot. Releasing it balanced all Canvas allocations.

Use one capture when the group settles together. Keep independently changing
pieces separate when they do not need a shared effect. When group alpha or
a shader needs their combined pixels, retaining inner work can save paints
while each changed pose still requires the enclosing pass. Avoid a global
automatic flattening policy until real screen costs justify it.

## Failure and lifetime cases

Same-size asset replacement repainted the affected visual without solving
geometry. A larger intrinsic size remeasured its consumer. Font replacement
reflowed both dependent labels while a color-only change kept their metrics.
A stale result, missing file and out-of-bounds frame left the previous
revision in use. A missing optional Shader was attempted once, then used
the authored opacity fallback until replaced. Timed playback and hit policy
survived the change. A host-owned object remained unmodified and unreleased.
The reset test recreated manager-owned resources and dependent Canvases.

An early departure experiment exposed a distinction between the retained
source and its final appearance. Giving the source away would omit the
Shader. The final implementation transfers an ordinary bake directly and
performs one isolated replay for a material. It preserves padding without
granting the ghost focus, capture or hit regions.

## Replacement boundary in Quali

From `sandbox/quali-on-forma`, both `lua tests/run.lua` and
`luajit tests/run.lua` passed with the prepared fixture. Baseline coverage
remains 24 faces, 184 highlighted fragments, 36 inline icons and 2,880
idle draws. The separate 120-print case retained 8,208,176 texels over
14,400 idle card draws and changed one sprite.

The new integration (`quali-on-forma/tests/surfaces.lua`) asks the
existing face to describe its art slot and specializes only that part with
`F.replace`. The original layout supplies its size. The existing profile
supplies frame data. The existing prepared text and keyword occurrence
survive movement and shader changes. Two 400-wide prints share a sheet
and Shader. On a frame change the active print repaints one sprite and
captures the sprite and group. Its sibling keeps the original pose and
four original captures. Releasing one print leaves both assets available
to the other. Final unmount releases both.

This is a headless replacement proof. The shipping client, its game
authority and the ordinary viewer still use their original paths. The
next trial should run the candidate beside the original renderer on
the same authorized printing. Compare the actual atlas crop, pixel grid,
tint, filter, alignment, alpha and hover boxes at both inspector widths.
In particular, Quali's native sprite-art path snaps a scale and origin to
its pixel grid. A generic scaled image has no knowledge of that policy.
Preserve the existing placement adapter if the pixels differ. Compare
two simultaneous views, closing and reopening, resize and a failed asset
revision before switching a host. Keep the original route independently
selectable until that evidence exists. Do not move gameplay or intent
routing into the resource manager.
