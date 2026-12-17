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
[F.grid.range and F.window](../tests/layout/windows.lua). A window holds only the supplied slice. Keys must be stable strings. Change a live child's properties explicitly or give replacement content a new identity. The builder runs only for incoming keys. Its optional second return value runs after successful reconciliation. Quali owns its card dimensions and selection rules.

## Controls

Use [F.pointer](../forma/standard/pointer.lua) to read a channel after drawing. Call
`pointer:refresh()` after each presentation. Pass the pointer to `F.navigation(pointer)`
for directional `move`, `activate` and `modal(predicate)`. Dismiss with `modal(nil)`.
Route pointer events through `navigation:pick` while a modal is active.
An application must still decide which commands to accept.

`F.gesture(pointer, { threshold = 8, hold = 0.5 })` captures a stream on
`press(x,y)`. Supply elapsed seconds to `move(x,y,dt)` during a hold.
Call `release(x,y)` or `cancel()` on focus loss. Separate streams can hold the same
visit. A drag stays active after crossing its threshold, including on release.
Use [button state painters](../tests/feedback.lua) for disabled, pressed,
selected, hovered, focused and normal appearances, in descending precedence.
A missing state falls back to the normal painter or the button's draw function.

## Structural movement

Wrap each moving occurrence in its own `F.layer` with numeric transitions on
`offset_x` and `offset_y`. Reserve those properties for reflow. Before editing
membership, call `local poses = F.reflow.capture(by_id)`. After reconciliation or
remounting, call `F.reflow.apply(poses, next_by_id, { reduced = false })`.
Both maps use stable IDs and mounted layer handles in the same root coordinate
system. A new item may receive an `origin` with x and y. The operation translates
the new layer from the prior presented position. It does not transfer ownership,
copy focus, animate size or handle removal. Use [departure](../tests/playback/departure.lua)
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
A box can contain a point without accepting actions. Inspect the action channel
for input authority. Use `visit:explain(name)` for binding provenance and
`scope:impact(token)` for consumers.
