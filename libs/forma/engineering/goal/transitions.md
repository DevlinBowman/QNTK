# Milestone 4A · Visit continuity and transitions

[Design](engine-design.md) · [Acceptance and observations](../audit/transitions.md) · [Playback proposal](motion.md)

A property already owns its current local value, validation, bindings and
invalidation. Keep that owner. A transition adds a destination and a finite
interval. A layer adds a presentation transform independent of layout. A key
lets the same visit survive a change of order.

## Start with a property

```lua
local F = require("forma")
local Slide = F.transition {
    duration = 1,
    ease = function(t) return t end,
}
local Tile = F.layer:extend {
    transitions = { offset_x = Slide },
    hit = "presented",
}

local ui = F.new()
local item = Tile { body = F.bake(F.meter {}) }
local row = ui:mount(F.row {
    F.key("A", item), F.key("B", item), F.key("C", item),
})
local b = row:item("B")
b:set("offset_x", 100)
ui:advance(0.5)
assert(b:property("offset_x") == 100)
assert(b:presented("offset_x") == 50)
b:set("offset_x", 20)
assert(b:explain("offset_x").transition.from == 50)
row:reconcile { "C", "A", "B" }
assert(row:child(3) == b)
```

Call `ui:advance(dt)` once per host update with nonnegative finite seconds.
It returns the number of runs advanced. Zero elapsed time does no work.
Drawing reads the published sample. Advancing does not require LÖVE.
The host owns time scaling and pausing for this batch.

- A transition belongs on an unbound numeric property. Apply it in a
  definition, specialization, part patch or declaration. A bound consumer
  shares the source's presented value. It cannot start a second clock.
- A write to the current destination is a no-op. A new destination starts
  from the currently sampled value. The first transition from an automatic
  width or height starts at its measured size. Explicit dimensions stay explicit.
- `visit:property(name)` returns the requested destination. Drawing,
  measurement and arrangement read the current sample. `visit:presented(name)`
  returns that value. `visit:explain(name)` traces a binding to its owner
  and reports a running interval or the last terminal reason.
- `visit:cancel(name)` keeps the current sample. `visit:settle(name)` goes to
  the requested destination. Both return false for an idle property.
  A duration of zero writes immediately. Set a transition entry to false
  in a specialization to remove it.
- Invalid destinations fail before retargeting. The player validates all
  samples before applying a batch. A rejected sample or geometry solve
  leaves the previous values and elapsed times available for recovery.

## Author timing in Forma

```lua
local function easeIn(duration)
    return F.timing {
        duration = duration,
        sample = function(from, to, t)
            return from + (to - from) * t * t
        end,
    }
end

local Charge = F.meter:extend { transitions = { value = easeIn(0.4) } }
local Quick = Charge:extend { transitions = { value = easeIn(0.15) } }
```

A sampler is pure. Forma owns the exact starting and ending values and
calls the sampler for intermediate progress between zero and one. Outputs
must satisfy the same range as a direct write. Timing handles support
`:describe()` and `:extend { duration = ... }` or replacement of `sample`.
The [standard transition](../../forma/standard/motion/transitions.lua) uses this public
constructor. The [application version](../../tests/support/applications/motion.lua)
takes the same tests with a different interpolation expression.

## Project the settled box

Use `F.layer { body = declaration }` or supply one positional child.
A custom `F.layout { projected = true, ... }` has the same pose properties.
The layer's local origin is its top left. Uniform nonnegative `scale`
applies before `offset_x` and `offset_y`. Ancestor transforms compose in order.
Moving a layer leaves its layout box and its siblings' placement unchanged.
Changing the actual gap of a row or the width of a component requests layout.

| Query | Space |
| --- | --- |
| `visit:bounds()` | Layout relative to the parent |
| `visit:bounds("root")` | Resting layout in root coordinates |
| `visit:bounds("presented")` | Current projected pose in root coordinates |
| `ui:hit(x, y)` | Root-local point after a successful draw, including ancestor clips |

Choose `hit = "presented"` to follow the layer, `"layout"` to ignore its
own pose, or `"none"` to exclude its whole subtree. A zero scale cannot
win a hit. A changed pose requires a successful draw before the next pick.
The host inverts any additional transform outside the UI.

A projected or keyed layout splits an enclosing bake so independent children
retain their own pixels. Put one layer around a whole static group to move
it in a single submission. A moving layer containing live and baked children
preserves their stacking order. Opt in with `F.bake` as before.

## Own state for the visit

A key is a nonempty string local to a layout. Use distinct keys for multiple
appearances of the same subject. Start empty with `F.column { keyed = true }`.
A keyed layout takes only keyed children. Reach a child's own named parts
through `row:item(key):part(name)`. Ordinal children and generated text
embeddings keep their original contracts.

```lua
ui:focus(b)
local claim = ui:capture("pointer", b)
row:reconcile { "A", "C" }
assert(not b:alive() and claim:status() == "cancelled")
row:reconcile { "A", F.key("B", item), "C" }
assert(row:item("B") ~= b and not claim:release())
```

Reconciliation accepts retained keys and new `F.key` entries. A retained
key may repeat its identical declaration. Edit properties on the visit with
`:set`. A different declaration under a live key is rejected to prevent an
implicit reset. A failed insertion preserves the old layout and ownership.
Reordering retains local property edits, bindings, focus, claims, surfaces
and active runs. Removal cancels claims and runs, releases surfaces and
invalidates old handles. A new root retires the entire old tree.

Focus and stream claims are explicit host operations. Query `ui:focused()`,
clear with `ui:focus(nil)`, end a claim with `:release()` or `:cancel()`,
and read its state and reason through `:status()`. A successful release ends
ownership only. The host decides whether an action is still permitted. Focus
navigation, gesture arbitration and retained departures have later contracts.
