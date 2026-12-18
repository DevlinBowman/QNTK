# Milestone 4B · Animation and choreography

[Transitions](transitions.md) · [Evidence](../audit/playback.md) · [Compositing](compositing.md)

A transition follows a changed property. A clip describes a pose over an
interval. A group describes which pieces can overlap and which facts release
the others. One player for a mounted UI owns elapsed time, runs and cues.
The application supplies the clock input and chooses what to depict.

## From a sheet to a reaction

```lua
local player = F.player(ui)
local Swipe = F.frames {
    clock = "sheet", count = frames.count, interval = frames.duration,
    marks = { [contact.cue] = contact.frame },
}
local Flash = F.clip {
    clock = "flow", duration = feedback.duration,
    sample = function(t) return { impact = t } end,
}
local swipe = Swipe { target = effect }
local group = F.parallel {
    swipe,
    F.after(swipe:mark(contact.cue), Flash { target = effect }),
}
local run = player:play(group, {
    owner = panel, occurrence = receipt, lane = subject,
})
```

The [strike fixture](../../tests/features/playback/strike.lua) reads Quali's sheet,
contact and feedback profile. A second independent consumer builds a
[badge entrance](../../tests/support/applications/playback.lua). Neither the player
nor the renderer knows what a badge or a strike means.

- `F.clip` takes seconds, an optional clock name (default `motion`) and
  a pure normalized sampler returning a property table. The endpoints are
  sampled at definition time for validation. Keep output names and types
  stable. `Clip:preview(t)` never emits cues. `Clip:extend{...}` preserves
  required outputs and marker names. Clip markers use seconds.
- `F.tween` interpolates one named property. `F.frames` converts one-based
  marker frames and the selected pose from the same interval. The default
  property is `frame`. A custom stepped clip sets `step` to a positive
  divisor of its duration. A marker-free loop runs independently until
  stopped. A finite join or lane cannot wait on it.
- Each call to a clip creates a distinct invocation. `F.sequence{...}`
  waits for completion, `F.parallel{...}` joins all children, and
  `F.after(invocation:mark(name), child)` names the exact source within the
  group. `F.delay(seconds, clock)` and `F.stagger{interval=..., children=...}`
  express offsets. A plan can be played again with fresh run state.
- Writing an output twice needs an explicit completion order. Separate
  layers can compose independent transforms. A reserved field excludes
  ordinary edits and competing transitions for the run's lifetime.
  Other fields on the same visit remain editable.

## Clock and delivery

Call `player:advance(dt)` once per update. It includes `ui:advance(dt)`
for 4A transitions. It returns the combined number of scheduled samples.
`player:set_rate(name, n)` changes only that playback domain. Zero pauses it.
Deadlines are host seconds from player creation. A late tick forwards the
remaining host interval to the receiver at the receiver's rate.

Drain with `player:drain()` after publication. Each cue carries `run`, `id`,
`occurrence`, `target`, `name`, `time` and declaration `order`. Ordering is by
crossing, admission, declaration and finally name for simultaneous marks on
one invocation. Time zero counts. A draw cannot generate another timed cue.
The host chooses sound, input policy, routing and deduplication. An occurrence
is an opaque correlation value. Replaying the same plan intentionally creates
a new run. The strike fixture scopes duplicate suppression to one batch.

## A submitted frame and an external result

```lua
local route = player:play(F.sequence {
    Cover { target = curtain },
    F.parallel { F.presented(curtain), F.wait("ready") },
    Reveal { target = curtain },
}, { owner = scene })

-- In the host's successful load callback
route:signal("ready")

-- At the end of the intended window draw
local frame = player:draw()
if frame then player:acknowledge(frame) end
```

Either fact can arrive first. Signals latch once per name and run.
Cancel on route failure. The host commits the route. Loading time never
advances the reveal. `F.presented(hand)` can likewise require a drawn gap
while a sibling is hidden. Name a visible container enclosing the gap.

A receipt covers only outstanding waits in the latest successful window
draw. A failed or offscreen draw supersedes the previous receipt and returns
no proof. Reordered, repeated and cancelled receipts release nothing. The
test uses positive projected rectangles, ancestor clips, viewport and host
scissor under translation and positive axis-aligned scaling. Submission does
not prove physical scanout, opacity, sibling occlusion or shader coverage.
A host compositing through its own Canvas needs a future explicit submission
boundary. Never acknowledge from an intermediate render pass.

## Lifetime and ownership

`owner` is required. An optional `lane` queues whole groups for one opaque
key. A run takes its `hide = { visit, ... }` holds on activation. Each hold
suppresses paint and picking while retaining layout. Focus and capture are
separate host concerns. Removing an owner, target or held visit cancels its
runs. Reusing the key creates a new visit.

- `run:cancel()` leaves the latest published pose and revokes undrained
  cues. `run:settle()` explicitly takes final poses and skips waits. A queued
  settlement respects its lane. Use `reduced = true` to remove timed motion
  and incidental cues while preserving external and submission waits.
- `run:status()` is queued, playing, finished, settled or cancelled.
  `run:explain()` snapshots owner, identity, remaining prerequisites, clocks,
  poses and deadlines. `player:stats()` counts active runs, node wakeups,
  scheduled samples and changed fields. Completed graphs leave the player.
  The host owns drained cues and any terminal handles it keeps.
- `player:reset()` cancels all live runs and drops pending cues and receipts
  when the host restores a snapshot. Rates and host time continue.
- `local exit, canvas = F.departure(face)` transfers a previously drawn,
  isolated clean bake or freezes a material group. Mount the returned declaration in a host-selected
  position, animate that visit and remove it before calling `canvas:release()`.
  It has no input regions. A replacement gets fresh pixels and rights.
  A [material group](compositing.md) can freeze several contributing surfaces together.

## Public boundary

The [standard library](../../forma/standard/playback/) depends on public
records, UI and visit methods. The runtime has no graph, clock or cue policy.
`ui:lease{owner, targets, outputs, hide, group, retire}` reserves visit rights.
Each output is a `{target, values}` example checked against the mounted schema.
A shared group permits reservations in a lane. Only one writer can activate.
`lease:activate()`, `lease:publish({[visit] = values})` and `lease:release()`
bound a writer. `lease:publish(visit, sampler, ...)` evaluates a pure sampler
under the UI write guard. The retirement hook is for cleanup. Each published
batch validates before mutation. A throwing sampler cancels its run, leaves
earlier successful publications in place and lets independent runs finish.
`visit:visible_bounds()` and `visit:take_bake()` supply the two visual facts
the public player and departure helper cannot infer from property values.
