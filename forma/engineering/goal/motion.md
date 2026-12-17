# Motion, transitions and effects

[Forma design](engine-design.md#iv-changes-over-time) · [Quali observations](../audit/motion.md) · [Baking](baking.md)

**Design and implementation.** [Milestone 4A](transitions.md) implements numeric
transitions, keyed visits and projected layers. [Milestone 4B](playback.md)
implements public Lua playback and retained departures. [Milestone 4C](compositing.md) adds managed resources and material replay. The examples below describe the direction across milestones.
Compare the Quali reference probe (`audit/quali/motion.lua`) and
[4A measurements](../audit/transitions.md) before extending the runtime.

## What changed, and what should play?

A button changing state needs a transition to its new value. Two notifications
with equal text may each deserve an entrance. An idle sprite can loop without
either changing. A shader can style any of them, even while time is stopped.

| Author intent | Trigger | Ownership and completion |
| --- | --- | --- |
| Transition | A resolved destination changed | One visit and property. Retarget from its presented value. An equal destination does nothing. |
| One-shot playback | The host admits a particular occurrence | One run per admitted invocation. Two runs can use the same definition, subject and destination. |
| Loop | An owner needs a repeating sample | Pause, catch up or restart by explicit policy. An ambient loop never holds a finite sequence open. |
| Material | A drawing input changed | A draw or composited layer. Time is an optional input. A constant material has no update cost. |

Keep destination, presented value and final layout separate. A posed layer
can move a baked subtree without moving its siblings. Animating a measured
width deliberately incurs layout work. For hit testing choose final layout,
presented pose or no input. Preserve clipping and map pointer coordinates
through the same displayed transform. A singular transform cannot win a hit.

## The common case

```lua
local Lift = F.transition { duration = 0.12, ease = easeOut }
local Tile = F.layer:extend {
    hit = "presented",
    transitions = { offset_y = Lift },
}
local tile = ui:mount(Tile { body = F.bake(face) })
tile:set("offset_y", -8)
```

A normal property write remains the way to express intent. The transition
borrows the property's validation and interpolation contract. Custom easing
functions receive normalized time. Keep interpolation, curves, tweening,
keyframes and frame-sheet sampling in the standard library or in user code.
A custom sampler uses the same contract. Only the affected outputs publish.
A second writer requires explicit replacement, queuing or a declared mixer.
A hover offset and a shake may also compose on separate nested layers.

## Author a reusable sequence

A clip is a finite interval with a sample and optional named markers. Sampling
an arbitrary time is pure. Crossing a marker during forward playback can
release dependent work. The same clip can be sampled for preview without
playing sounds, advancing a queue or publishing any cue.

```lua
local Arrive = F.clip {
    clock = "motion", duration = 0.24,
    sample = function(t) return { opacity = t, offset_y = 12 * (1 - t) } end,
    marks = { landed = 0.20 },
}
local Quick = Arrive:extend { duration = 0.16, marks = { landed = 0.14 } }
local entry = Quick { target = row }
local show = F.parallel {
    entry,
    F.after(entry:mark("landed"), Pulse { target = badge }),
}
local run = player:play(show, { owner = panel, occurrence = receipt })
```

Here the sample receives normalized progress, and marker times are seconds
on the clip's clock. A sheet adapter converts the start of one-based frame
`i` to `(i - 1) * frameDuration` once, using the same data that selects the
image. Specialization must preserve required markers and output properties.
Reject invalid times, missing targets, incompatible outputs, cycles, ambiguous
writers and waits on unbounded work before replacing any current playback.

`sequence` waits for the preceding item to finish. `parallel` joins its finite
children. Stagger is a set of delayed starts. A marker reference names one
child invocation within this composition, even if a sibling uses the same
clip. These helpers can all lower to the same start, interval and dependency
operations. Ordinary Lua can generate them. Avoid a second scripting language.

For a Quali strike the application adapter would build the following group
for each already-confirmed target. The source animation belongs outside this
group so multiple targets never repeat it.

```lua
local swipe = TargetSwipe { target = hit.visual }
local reaction = F.parallel {
    Flash { target = hit.visual },
    NumberRise { target = hit.number },
}
return F.parallel {
    swipe,
    F.after(swipe:mark("damage_contact"), reaction),
}
```

The adapter imports the marker from the profile. Quali maps published facts
to exact targets, lanes, authorized artwork, fallback effects and audio.
A badge landing can release a sound and a glow using the same machinery.
A reusable effect never reaches into its siblings to start their controllers.

## Guarantees the player owns

1. **One playback lifetime.** A reusable definition owns no elapsed time.
   A run belongs to an owner visit and has a fresh identity. The host consumes
   detached evidence and deduplicates replayed journal entries. Scope any
   deduplication to the host's declared lifetime. A subject ID is insufficient.
2. **One host clock input.** The host advances the player once. Named clocks
   derive elapsed time using their own rate and pause state. Preserve the
   crossing instant so a receiver catches up in its own clock. Split at rate
   changes. A paused receiver accrues no elapsed time. Do not divide by zero.
3. **Two kinds of progress.** A timed marker fires once when crossed, even if
   a frame skips the entire clip. Include time zero on admission. Order ties
   by admission and declaration order. A required visible pose instead waits
   for a host acknowledgement identifying the frame and run. An offscreen
   bake, duplicate draw, failed draw or stale receipt cannot release it.
   The receipt confirms submission to the intended view, not physical scanout.
4. **External readiness.** A loading cover may require both acknowledgement
   and a host result. Either can arrive first. Exclude blocked time from the
   reveal. A failed route aborts the run. The host alone changes routes.
5. **Independent ownership.** A lane serializes groups for an opaque key.
   Quali may choose a Spot, while a notification list chooses a slot. Parts
   within a group may overlap. Two visibility holds require two releases.
   Terminating one owner cannot reveal a subject still held by another.
6. **Exactly one terminal result.** Finish, cancel and settle-to-destination
   are distinct. Cancellation revokes undelivered cues, releases holds and
   retires dependent waits. Reduced motion settles necessary presentation
   changes and skips incidental cues by explicit policy. Restoring a snapshot
   cancels its old runs. A new visit with the same key never inherits them.
7. **Bounded inspection.** Explain the declaration, owner visit, occurrence,
   clock, presented sample, next wakeup, pending prerequisite and terminal
   reason. Keep completed evidence only under an explicit retention budget.

Draw reads a published sample. Advancing collects ordered cues for the host
to drain after publication. The host can use a cue for sound or to sequence
another visual. It alone decides which work delays input. The latest
authorized state governs every command, even during a retained departure.

## Shader and surface boundary

```lua
local Dissolve = F.material {
    shader = dissolveShader,
    uniforms = function(pose, surface)
        return { dissolveProgress = pose.progress, effectSize = surface.size }
    end,
    padding = 16, fallback = fade,
}
local departure = F.layer {
    body = F.bake(face), material = Dissolve, hit = "none",
}
```

The host supplies a native LÖVE Shader and the application supplies the GLSL,
uniform mapping, quality policy and fallback. A direct visual may already
use LÖVE. A group effect needs a bounded source image when the combined
alpha, overlapping children or nested shaders matter. Apply it at replay.
Reuse a compatible baked source. A padded temporary target may be needed
for pixels outside the source bounds. Never sample the active render target.

Keep placement, source pixels and effect uniforms independently dirty. Moving
a static card or animating a dissolve must leave the face and its measured
copy intact. A live child inside a filtered group may require recompositing
that group. Preserve reusable inner layers and report the actual extra pass.
Distinguish local units, target texels and screen position at the material
boundary. Track DPI, padding, clipping and premultiplied alpha.

Bind the complete per-use uniform set on each material switch. Restoring
graphics state alone cannot undo values stored on a shared Shader. Restore
the host target, shader, transform, color, clip and blend state on failure.
Fallback must preserve timing, visibility cleanup and input policy.

## Implementation order and acceptance

- **4A. Visit continuity and one transition.** Start with the existing
  [reorder and interruption case](../audit/design-tests.md#3-reorder-and-interrupt-motion).
  At x = 50 retarget to 20 without a jump. Exercise fixed and moving hit
  geometry, an equal write, removal and immediate key reuse.
- **4B. Playback in public Lua.** Prove the same scheduler with the reference
  strike and an unrelated badge arrival. Add a visible-frame wait using a
  hand gap and a scene cover. Compare split and skipped frames, reordered
  acknowledgements, pause, cancellation, overlapping holds and reduced motion.
  Require the same checks for a user-authored clip and a standard one.
- **4C. Compositing.** Compare a moving inspector card and a filtered menu
  group. Verify native pixels, sibling isolation, missing shaders, nested
  effects, two users of one shader, changing DPI and a throwing painter.
  Retire duplicate capture and restoration code only after matching both uses.
- **Work budget.** Index active runs, due discrete samples and explicit waits.
  With 120 idle cards require zero motion samples, layout, text preparation
  and rebakes. With one stepped sprite require one repaint per changed pose.
  With one moving baked card require only its projection and composite to
  change. Count wakeups, affected visits, texture bytes and passes separately.

Keep these as standard-library experiments until public composition fails.
The strongest candidates for runtime support are visit retirement, pose-aware
picking and applying a material to an existing retained surface. A public
Lua scheduler can be tested independently with a fake clock first.
