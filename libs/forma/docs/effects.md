# Motion and visual effects

[Prefab ownership and geometry](prefabs.md) · [Playback](../engineering/goal/playback.md)

## Look up a parameter

Run these commands from the Forma directory. The filter matches any part of a
name. Omit it for the complete list, including nested defaults.

```sh
lua tools/prefabs.lua fall
lua tools/prefabs.lua squash
lua tools/prefabs.lua visual
```

```lua
local motion = require("forma.prefabs.motion")
local fall = motion.fall { duration=.24, speed=2, ease=motion.ease.quadIn }
local quick = fall:extend { speed=3 }
local defaults = motion.fall:parameters()
local settings = quick:options()
local controls = fall:adjustments()
local slower = fall:adjust { speed=1 }
assert(controls.speed.value==2 and slower:options().speed==1)
local pose = quick:preview(.5, {from={x=0,y=0}, to={x=0,y=80}})
assert(defaults.speed==1 and settings.speed==3 and pose.y==20)
```

Each effect owns its settings. Duration is in seconds. A speed of 2 divides
the playback time and marker times by two while keeping the same path.
`ease` maps normalized time to progress. Choose `linear`, `quadIn`, `quadOut`,
`smooth`, `power(exponent)`, `reverse(curve)` from `motion.ease` or pass Lua.
Angles are radians. Distances are logical units. Positive y points down.

## Script and compose

```lua
local F = require("forma")
local motion = require("forma.prefabs.motion")
local arc = motion.arc {
    speed = motion.input("tempo", 1),
    height = motion.input(function(use) return use.inputs.rows * 12 end),
}
local flight = arc {
    target = token, from = source, to = destination,
    inputs = { tempo=1.5, rows=4 },
}
local response = motion.mix {
    duration=.22, motion.pop {amount=.16}, motion.shake {amount=2},
}
player:play(F.sequence { flight, response {target=token} }, {owner=token})
```

- A timed motion binds its settings when called. Plain invocation fields
  fill unspecified settings. Explicit `use.options` overrides a preset for
  one call. A named input reads `use.inputs` with an optional fallback.
  Scripted inputs run once per binding. `recipe:clip(use)` returns an ordinary
  Forma clip for repeated previews. `recipe:preview(t,use)` binds afresh.
- Provide `map=function(pose,t) ... end` to edit the fresh sample, or
  `channels={angle="heading"}` to publish a different property name.
  The target must declare the sampled properties. Standard clip options
  include `clock`, `marks` and `loop`. Use a separate player run for loops.
- Use `F.sequence` for ordered work and `F.parallel` for separate writers
  with independent durations. `motion.mix` deliberately shares one progress
  value among its timed children. Children inherit placement and named inputs.
  The mixer applies its own ease, map and channel names once. Each child can
  declare its own easing. The mixer adds offsets, angle and shear, multiplies
  scales and requires matching pivots. For other overlaps supply
  `combine=function(result,sample,index,t) ... end` and write into result.
- `motion.define(defaults, bind)` gives application effects the same API.
  Include `duration` in defaults. The binder receives resolved settings and
  the invocation. Return a pure function of progress producing properties.
- `rebound` and `leap` are plans. Use `:parts(use)` to bind individual phases,
  `:extend(patch)` to substitute them and `:options()` to inspect the recipe.
  `rebound` accepts approach, impact, flight, rotation and landing. `leap`
  accepts anticipation, flight and landing. `hitstop {duration=.04} {}`
  inserts a hold between phases in a sequence. Sibling clocks keep running.

## Motion index

Read `from` and `to` as points, rectangles or visits. If omitted, `from`
reads the target's presented x and y. Relative effects use `offset_x` and
`offset_y`. For deformation, map local artwork points through
`motion.transform(pose,width,height,x,y)` in a mesh or pixel renderer.
The helper applies local deformation, scale, rotation and displacement.
Draw the result at the desired position. Supply a plain sample table with
the channels you use. Layout and hit regions remain independent.

| Family | Constructors | Main inputs |
| --- | --- | --- |
| Elasticity | `squash`, `stretch`, `squashStretch`, `jiggle`, `crumple`, `press`, `releaseSpring` | `amount`, `axis` (x or y), `pivot={u=.5,v=1}`, `volume` from 0 to 1. At 1 the two scales preserve area. For squashStretch, `compress`, `pause`, `extend` are fractions of the duration. Leave time for recovery. |
| Local shape | `bend`, `shear`, `ripple`, `wobble`, `inflate`, `deflate` | Amount, pivot, waves, cycles, decay or settle. Bend and ripple require sampling along the shape. |
| Directed impulses | `anticipation`, `windup`, `followThrough`, `recoil`, `knockback`, `punch` | `direction={x=1,y=0}`, distance, attack, tension or resistance. Windup and knockback retain their end displacement. |
| Destination | `fall`, `arc`, `hop`, `skip`, `overshoot`, `spring`, `skid`, `snap`, `slam` | From and to. Height or absolute peak for arc, count and decay for skips, cycles and decay for springs. |
| Travel | `toss`, `swoop`, `boomerang`, `roll`, `ricochet` | From and to. Turns, control point, width, radius or contact normal and restitution. Ricochet treats to as impact. |
| Orbit | `orbit`, `spiral` | `around` placement, radius, aspect, angle, turns and final radius `finish` for spiral. |
| Velocity | `inertialDrift`, `flick`, `catch` | From, `velocity={x=80,y=0}` in units per second. Friction for drift, gravity for flick, to for catch. |
| Rotation | `spin`, `tumble`, `pendulum`, `teeter`, `topple`, `lean`, `lookAt` | Turns or angle. Lean and lookAt take from and to. Use `facing` for the artwork's forward angle. |
| Impact | `shake`, `rattle`, `shudder`, `stagger`, `flinch`, `pop`, `bounce` | Amount, cycles, decay, steps, distance or angle. Bounce takes `at` and height. |
| Ambient | `breathe`, `sway`, `float`, `hover`, `twitch`, `fidget`, `pulse`, `restlessness` | Cycles, phase and effect-specific amplitude. Pass `loop=true` to repeat. Pulse accepts any numeric property. |

## Handling

Use these as ordered entries in [drag behaviors](using-components.md#attaching-drag-behavior).
They read the pointer sample directly. Their mutable state belongs to each grab.

| Constructors | Controls |
| --- | --- |
| `lift`, `swing`, `bob`, `pickupPop` | Lift offset and scale, spring frequency, decay, travel and limit, pop duration and amount |
| `dragLag`, `tilt`, `peel`, `dangle` | Response, angle, lift distance, gravity, damping and travel |
| `rubberBand`, `tether`, `magnetism`, `repulsion` | Length or radius, resistance or strength, falloff. Anchor defaults to the grab origin. Pass a placement or `function(pose,sample)` for a live anchor. |
| `velocity` | Response controls how quickly measured velocity follows the pointer, including motion on the release event. Pass `pose.velocity` to a timed motion on release. |

## Palette-based visual feedback

```lua
local visual = require("forma.prefabs.visual")
local sparks = visual.spark { count=8, grid=4, duration=.28, property="burst" }
local plan = sparks {target=overlay}
-- In the overlay painter, while the run is active
sparks:draw(c.burst, {at=impact, ink=palette.gold})
```

A visual recipe writes 0–1 progress into its named property. Supply your own
palette ink as an RGB or RGBA array. `:draw(t,context,g)` paints squares on
the logical grid through LÖVE. `:emit(t,context,plot)` instead calls
`plot(x,y,ink,size)`. For scripted visual settings, keep the bound result of
`recipe:bind {inputs=...}` for playback and drawing. The host controls when
an effect replaces or overlays the original drawing.

- `impactLines`, `spark`, `dustPuff`, `shockwave` and `shadowSeparation` take
  `at` and `ink`. Set `context.height` to track the current shadow separation.
- `flash`, `blink`, `silhouette`, `ghost`, `smear` and `pixelScatter` use
  `context.pixels`, an ordered array of local `{x=...,y=...,ink=...}` samples.
  Supply a replacement ink for flash and silhouette. Smear accepts dx and dy.
- `trail` and `afterimage` take an application-maintained `history` of
  placements, oldest first. Afterimage also takes sprite pixels. Echoes use
  sparse samples so the palette stays intact.
