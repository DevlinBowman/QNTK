# Optional prefab library

A prefab packages a choice an application can make. It can have a particular
feel, such as a swinging grip or a rotating return. Import it by name.
The full distribution includes these modules. The core and forms packages
omit them. Loading Forma, mounting a control and attaching a plain drag
leave every prefab unloaded.

## Ownership

- Build prefabs with the same public API available to applications. Foundation,
  runtime and standard modules must work with the prefab directory absent.
- Keep reusable definitions independent of a particular screen. A motion
  invocation binds its own geometry and targets. The screen owns its player,
  decision to play, clocks, cancellation and rendering.
- Expose the parts of a choreography for direct use and substitution. Keep
  optional conventions here, including default curves, gravity and pivot
  choices. The application supplies eligible objects and gameplay decisions.
- Use ordinary Lua modules for these recipes. A scoped package can separately
  share typed values across a family of components.

## Designate placements

`require("forma.prefabs.spatial")` accepts logical points, plane rectangles
with `w,h`, bounds with `width,height`, and mounted visits. Use one coordinate
space throughout. Visits yield their presented root bounds.

```lua
local space = require("forma.prefabs.spatial")
local home = space.capture(slot)
local destination = space.center(home)
local edge = space.anchor(slot, .5, 1)
local below = space.nextRow(edge, home)
```

A capture retains a detached placement, including its size. Passing a visit
directly to a recipe resolves it when binding an invocation. Rebinding uses
the latest geometry. A running clip keeps the bound coordinates.

- `space.point(x,y)`, `center(source)` and `offset(source,dx,dy)` return points.
  Offsets start at the center. `anchor(source,u,v)` uses fractions of the box.
- `reanchor(pose,box,u,v)` preserves the artwork's placement as a scaled,
  rotated grip changes pivot. The result includes the new angle and scale.
- `nextRow(point,row)` advances strictly downward to the next horizontal
  boundary of a regular grid. It uses the reference row's origin and height,
  preserves x and extends the spacing beyond the reference row.
- `distance(a,b)` measures center distance. `nearest(from,candidates)` returns
  the closest item and index, breaking ties in array order. An empty list
  yields nil. `contact(from,against,options)` uses a circular radius, defaulting
  to half the box width. Interior hits within `options.interior` use the crown.
  A point designates the exact contact.

## Find an effect

See the [motion and visual catalog](effects.md) for tuning, scripting, drag
behaviors and palette-based drawing. From the Forma directory, run
`lua tools/prefabs.lua` for all constructors or pass a name such as
`squash` to filter the list. The tool reads the constructors themselves.

## Compose motion

```lua
local F = require("forma")
local motion = require("forma.prefabs.motion")
local space = require("forma.prefabs.spatial")

local Return = motion.rebound {
    clock = "items",
    approach = motion.fall { speed = 1.5 },
    impact = motion.squashStretch { pivot = {u=.5, v=1} },
    flight = motion.arc { height = 48, duration = .36 },
    rotation = false,
    landing = motion.bounce { height = 4 },
}
local plan = Return {
    target = token,
    from = release,
    against = space.point(160, 300),
    to = slot,
}
local run = player:play(plan, { owner = token })
```

Use a mounted visual with numeric `x,y` properties for positions, `angle`
in radians for rotation, and `scale` for a lifted release. Draw these
properties in the visual's coordinate space. Omit `from` to start at the
target's presented x and y. A supplied release angle and scale recover to
zero and one during approach. The renderer controls pixel projection.

`motion.kind(value)` recognizes the motion recipe, rebound and leap families
without invoking the supplied value. Other attachments return nil.

Each constructor returns a reusable recipe. Use
`:adjustments()` on an individual motion recipe to read its independently
adjustable numeric fields. The values describe the declaration before per-use
inputs. Scripted inputs are omitted. `:adjust(patch)` validates the whole
patch and returns an extended recipe. Timed motions expose numeric duration
and speed. Bounce and squashStretch expose additional controls. Composite
recipes retain their named children in `:options()`. Call a recipe with a target and
placements to get a normal [playback plan](../engineering/goal/playback.md).
Times are seconds. Individual clips accept `clock`, `duration` and `marks`.

| Constructor | Bound geometry and defaults |
| --- | --- |
| `fall` | From origin to `to`, quadratic ease-in over .12 s |
| `arc` | To `to` through an absolute `peak` or a height above the higher endpoint, default 64 units over .42 s |
| `spin` | Signed `turns` about the pivot, default one full turn over .42 s |
| `bounce` | Rise and settle at `at`, default 6 units over .10 s |
| `rebound` | Fall to `against`, optionally play `impact`, arc and spin together, then bounce at `to` |

Replace `approach`, `impact`, `flight`, `rotation` or `landing` with a recipe
or a function returning a plan. A custom approach recovering a grip can
return its resolved timing as a second result. Set impact, rotation or landing
to false to omit it. The approach drives grip recovery. Rotation inherits
flight duration unless it declares its own. Each child receives `inputs`. Use `Return:parts(use)` to bind
the individual invocations for custom sequencing or marker dependencies.
The [inventory test](../tests/features/prefabs/motion.lua) shows this with a flash.

The [drag effects](using-components.md#attaching-drag-behavior) in the same
motion module are per-grab behaviors. Use `lift`, `swing` and `bob` in the
order you want. No effect registers input callbacks or advances a player.
