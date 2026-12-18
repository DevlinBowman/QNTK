# Building and inspecting a retained interface

## Named content and responsive rows

A slot replaces a whole declaration. Use a part patch when the original body and bindings should survive. A slot without a default occupies an empty column. The content becomes an ordinary named part, scoped to the enclosing component.

```lua
local F = require("forma")
local Entry = F.component {
    body = F.row {
        F.slot("leading", F.meter { width = 80 }),
        F.slot("trailing"),
    },
}
local Pair = Entry:extend { slots = { trailing = F.meter { width = 32 } } }
local ui = F.new()
local grid = ui:mount(F.grid.adaptive {
    minimum = 140, maximum = 260, gap = 12, row_gap = 8, width = 600,
    Entry {}, Pair {}, Pair {},
})
grid:set("width", 320)
local plan = grid:measurement()
```

The adaptive grid measures all children. For a large, fixed-pitch list use
[F.grid.range and F.window](../tests/features/layout/windows.lua). A window holds only the supplied slice. Keys must be stable strings. Change a live child's properties explicitly or give replacement content a new identity. The builder runs only for incoming keys. Its optional second return value runs after successful reconciliation. Quali owns its card dimensions and selection rules.

## Controls

Use [F.pointer](../forma/standard/input/pointer/hover.lua) to read a channel after drawing. Call
`pointer:refresh()` after each presentation. Pass the pointer to `F.navigation(pointer)`
for directional `move`, `activate` and `modal(predicate)`. Dismiss with `modal(nil)`.
Route pointer events through `navigation:pick` while a modal is active.
An application must still decide which commands to accept.

`F.gesture(pointer, { threshold = 8, hold = 0.5 })` captures a stream on
`press(x,y)`. Supply elapsed seconds to `move(x,y,dt)` during a hold.
Call `release(x,y)` or `cancel()` on focus loss. Separate streams can hold the same
visit. A drag stays active after crossing its threshold, including on release.
Use [button state painters](../tests/features/components/button_states.lua) for disabled, pressed,
selected, hovered, focused and normal appearances, in descending precedence.
A missing state falls back to the normal painter or the button's draw function.

## Attaching drag behavior

`F.attach(handle, name, value)` returns a new definition or declaration. A
mounted owner exposes the attachment through `owner:behavior(name)`. The
coordinator for that name decides what to do with it. The runtime stores
the attachment without invoking it.

Use `owner:behavior_names()` for the ordered names on a mounted visit.
`owner:replace_behavior(name, expected, value)` replaces an existing attachment
on that visit only. It returns false while busy, for nil values or a mismatched
current value. A new lookup sees the replacement. Previously bound work and
other visits retain their own values.

Attach a drag recipe to the visit that publishes the action region. Use
`F.button { drag = recipe }` or `F.draggable(handle, recipe)` for a custom
visual. Continue routing the pointer through `F.gesture` as above.

```lua
local held
local recipe = F.drag {
    anchor = "grab", capture = "on_claim", threshold = 8,
    present = function(pose) held = pose end,
}
local Token = F.button { drag = recipe }

-- In the application's foreground draw pass
if held then love.graphics.draw(image, held:placement(width, height)) end
```

The host chooses how to paint the source and the carried image. A plain
recipe follows the pointer. `anchor="center"` centers the image. The
default `"grab"` preserves the fractional grip within the pressed region.
`pose:placement(width, height, x, y, sx, sy)` also accepts an inset and scale
for artwork fitted inside that region. Capture normally begins on press.
`"on_claim"` waits for recognition. A recipe can override the gesture's
threshold and hold time. The optional gesture callback `grab(source,x,y)`
can decline presentation by returning false. Release and cancellation
clear `gesture:pose()` and call the active presenter with nil. For a completed
drop, `gesture:release(x,y)` returns the final drag pose as a fourth result
when one was presented. The host may use it to start a [motion prefab](prefabs.md).

Supply an ordered `behaviors` list to customize the pose. Each function
receives `(pose, sample, state)`. Adjust `pose.x`, `pose.y`, `pose.angle` in
radians or `pose.scale`. The sample supplies logical coordinates, deltas
`dx,dy`, grip `u,v`, `dt` and elapsed seconds. Every attachment has its own
state table for each grab. These changes leave hit testing untouched.

```lua
local effects = require("forma.prefabs.motion")
local floating = F.drag {
    behaviors = { effects.lift {scale=1.05}, effects.swing {}, effects.bob {} },
    present = function(pose) held = pose end,
}
```

See the [drag checks](../tests/features/input/drag.lua) for custom effects and
capture retirement. The effects module loads only on explicit request.

## Structural movement

Wrap each moving occurrence in its own `F.layer` with numeric transitions on
`offset_x` and `offset_y`. Reserve those properties for reflow. Before editing
membership, call `local poses = F.reflow.capture(by_id)`. After reconciliation or
remounting, call `F.reflow.apply(poses, next_by_id, { reduced = false })`.
Both maps use stable IDs and mounted layer handles in the same root coordinate
system. A new item may receive an `origin` with x and y. The operation translates
the new layer from the prior presented position. It does not transfer ownership,
copy focus, animate size or handle removal. Use [departure](../tests/features/playback/departure.lua)
to keep outgoing pixels independently of the old visit.

## Sharing raster results

```lua
local pool = F.canvas_pool(4 * 1024 * 1024)
local face = F.shared(pool, F.meter { width = 64, height = 8, value = 0.5 })
local ui = F.new()
ui:mount(F.row { face, face })
ui:draw()
local physical = pool:stats()
ui:unmount()
pool:trim()
```

Only opt in pure, deterministic paint with immutable inputs. Use the **same declaration**
for each occurrence. Put interactive regions outside the shared content. Resource
loans, input-dependent painters, region publishers, materials, keyed populations,
live branches and nested captures retain their normal private rendering paths.
External mutable state such as a changing closure or a canvas reset requires
fresh declarations and a fresh pool. Explicit refresh makes a visit private.
The pool reports estimated physical bytes at four bytes per texel. Per-UI stats
count logical references. Active borrowers may exceed the budget. The pool evicts
idle entries first and `trim()` releases all idle entries.

## Diagnostics

Call `ui:trace(48)` after mounting to retain up to 48 invalidations. Stop and
clear history with `ui:trace(0)`. `ui:inspect()` gives the hierarchy, focus,
captures, transition progress, geometry, surface counts and recent causes.
Pass root-local coordinates to narrow the report to visible boxes at a point.
Each reported node has detached `values` for presented numbers, flags and string `id` and `label` properties. Match a published region’s `path` to a node in the same frame. Keep the visit handle for any operation on the owner because another visit can later occupy the same path.

A box can contain a point without accepting actions. Inspect the action channel
for input authority. Use `visit:explain(name)` for binding provenance and
`scope:impact(token)` for consumers.
