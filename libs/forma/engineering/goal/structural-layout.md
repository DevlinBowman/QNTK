# Milestone 2 · Build layouts in Forma

[Authoring contract](authoring.md) · [Performance evidence and acceptance cases](../audit/layout-work.md) · [Current runtime](../progress.md)

**Implemented for fixed visuals.** The [standard row and column](../../forma/standard/layout/linear.lua)
and an [application row and Spread](../../tests/support/layouts.lua) use the
same public API. A layout needs no cache, mounted tree access or drawing code.

## Begin with two meters

```lua
local F = require("forma")
local P = F.props
local Small = F.meter:extend { width = 80, height = 6 }

local Fraction = F.number { min = 0, max = 1, default = 1 }
local Readout = F.component {
    properties = {
        amount = Fraction,
        reserve = Fraction,
        spacing = F.number { default = 8, min = 0 },
    },
    body = F.row {
        gap = P.spacing,
        F.part("main", F.meter { value = P.amount }),
        F.part("reserveBar", Small { value = P.reserve }),
    },
}

local ui = F.new()
local live = ui:mount(Readout { amount = 0.75, reserve = 0.5 })
local box = live:part("reserveBar"):bounds()
```

The row needs 248 × 12. Its children start at (0, 0) and (168, 0). Updating
`reserve` changes the filled length, while changing the first meter's width
moves the second. The row has no knowledge of fractions or meters.
Use `Readout:extend { spacing = 12 }` to change the template or
`live:set("spacing", 12)` for one instance. A new application layout accepts
children exactly as the standard row does.

## Structure and ownership

A layout is a callable definition, like a visual. Calling it with properties
and children produces a reusable declaration. `F.row { ... }` is an ordinary
use of one such definition. The following rules apply to every layout.

- Positional children or `children = items` establish order once. Validate the
  sequence before mounting. Store one ordered structure and derive its named
  lookup. Reject holes, mixed forms and duplicate public names.
- A component owns its exported parts and bindings. A layout owns the local
  placement of its direct children. Inserting a row between Readout and its
  meters must leave `P.reserve` and `live:part("reserveBar")` intact.
- A nested component starts its own public scope. Each meter can have a part
  named `bar`. Reach one through `live:part("main"):part("bar")`. An unnamed
  wrapper cannot expose or shadow a component's private children.
- The same declaration mounted twice has two visits. An ordinal addresses a
  child during a layout call. It does not identify an item across changes.
  [Keyed layouts](transitions.md#own-state-for-the-visit) own membership and reuse across reorder.
- Apply existing `:extend`, part patches, promotion and `F.replace` contracts.
  Replacing a layout must retain compatible child declarations and public
  bindings. An empty optional slot contributes no child and no gap.

## Write a layout

Expose two small, read-only views of the direct children. The only output
besides the requested size is placement. Use numeric results in the common
path so a loop need not allocate a rectangle or a closure per child.

```lua
local function define_row(F)
    return F.layout {
        properties = { gap = F.number { default = 0, min = 0 } },

        measure = function(m)
            local width, height = 0, 0
            for i = 1, m.count do
                local w, h = m:measure(i)
                width = width + w
                height = math.max(height, h)
            end
            return width + math.max(0, m.count - 1) * m.props.gap, height
        end,

        arrange = function(a)
            local x = 0
            for i = 1, a.count do
                local w = a:size(i)
                a:place(i, x, 0)
                x = x + w + a.props.gap
            end
        end,
    }
end

local Toolbar = define_row(F):extend { gap = 8 }
```

The standard library publishes `F.row` and `F.column` through a shared axis
mapping. An application can publish `Toolbar` from a Lua module. All three
use the same validation, dependency tracking, inspection and rendering.

| Public operation | Contract |
| --- | --- |
| `m.count`, `a.count` | Number of participating direct children in declaration order |
| `m.props`, `a.props` | Resolved properties of this layout. Track which phase reads each value. |
| `m.max_width`, `m.max_height` | Available content space after padding. An unconstrained axis has no finite limit. |
| `m:measure(i, maxWidth, maxHeight)` | Return the child's requested width and height. Omitted limits use the available space. Reuse a valid result under equivalent constraints. |
| `return width, height, plan` | Report desired content size. Optional private plan carries expensive decisions such as line breaks into arrangement. |
| `a.width`, `a.height` | Actual assigned content size after sizing rules |
| `a:size(i)` | Return the child's measured dimensions from this solve. Never invoke its measurement callback here. |
| `a:place(i, x, y)` | Assign a local origin once, using the child's resolved size. An optional pose can add a pivot and rotation in a later stage. |

The engine calls `arrange(a, plan)` with the retained plan from the matching
measure. For the first slice, measure each direct child once and place it
once. Keep the contexts and ordinals local to the call. The optional plan may
retain numeric decisions such as break indices, never a context or live child.
No callback needs absolute coordinates, previous frames, a global
screen object or a graphics context. A callback must depend only on its inputs
and immutable constants. Supply changing data through properties. Reading a
clock, a mutable upvalue or the live window would bypass invalidation.

## An independently authored layout

A hand, palette or thumbnail strip can overlap children to fit available space.
Keep the preferred dimensions when possible. Compress spacing down to zero
before allowing a fixed item to overflow. Leave the child's intrinsic size
unchanged. This example accepts equal-size items and checks the assumption.

```lua
local Spread = F.layout {
    properties = { step = F.number { default = 48, min = 0 } },

    measure = function(m)
        if m.count == 0 then return 0, 0 end
        local w, h = m:measure(1)
        for i = 2, m.count do
            local iw, ih = m:measure(i)
            assert(iw == w and ih == h, "Spread requires equal item sizes")
        end
        return w + (m.count - 1) * m.props.step, h
    end,

    arrange = function(a)
        if a.count == 0 then return end
        local w = a:size(1)
        local room = math.max(0, a.width - w)
        local step = math.min(a.props.step, room / math.max(1, a.count - 1))
        for i = 1, a.count do
            a:place(i, (i - 1) * step, 0)
        end
    end,
}

local strip = Spread { width = 140, Small {}, Small {}, Small {} }
```

The strip requests 176 units of content width. Its explicit width is 140.
The origins are 0, 30 and 60. At width 200 they become 0, 48 and 96. Changing
the available width can change placement without changing the intrinsic sizes
of any fixed child. A later fan can attach a bottom-center pivot and rotation
to each placement without changing how the rest of Forma finds it.

## Geometry resolution

1. **Measure locally.** An omitted layout dimension fits content within the
   available limit. An explicit dimension reserves that space. Preserve literal
   zero. Retain the distinction between omitted and zero in declaration data.
   Existing fixed visuals retain their current dimensions. Empty content
   measures zero before padding. A component with no explicit size adopts
   its body's size.
2. **Assign space.** Padding belongs to the container. The callback sees the
   inner box and places relative to its origin. Apply padding once. Fixed
   children can overflow. Record overflow and apply clipping only where
   requested. For future wrapping text, determine the available line width
   before asking for height. A parent cannot silently change that width
   during arrangement. Remeasure under a new constraint if it changes.
3. **Validate and publish together.** Require finite positions and finite
   nonnegative sizes. Negative local offsets and overlap are legal. Reject
   missing, foreign or double placements, dependency cycles and writes during
   evaluation. Identify the part, phase and input. A failed solve leaves
   the last complete geometry intact. Never pair it with partial new geometry.
4. **Project as needed.** `:bounds()` reports the arranged rectangle relative
   to the immediate parent, including padding. `:bounds("root")` composes
   ancestors up to the UI root. The host's external LÖVE transform remains
   outside that space. Use LÖVE's native transforms for drawing and inversion.
   A rotated bounding box is a broad test. Precise picking also needs the
   inverse pose, local shape, clips and declared hit policy.

## Runtime and inspection

[Composition](../../forma/authoring/composition.lua) validates the ordered
children before [mount](../../forma/runtime/mounting/tree.lua). Each declaration has
an independent visit at each use. Use `:child(i)` for structural order or
`:part(name)` for an exported part.

[Preparation](../../forma/geometry/publication.lua) resolves dirty geometry
before a bounds read or draw. [The solver](../../forma/geometry/solve.lua)
reuses fixed child sizes and stops propagating changes when the enclosing
size stays constant. Failed layout edits roll back together. Measurement
plans accept finite numbers, strings, booleans and acyclic plain tables
with string or numeric keys. Each arrangement receives its own copy.

After changing `spacing` to 12, inspect
`live:part("reserveBar"):explain_bounds()`. The preceding width is
`children[1].width == 160`, the gap is `inputs.gap == 12` and the result
is `bounds.x == 172`. The report also includes placement owner, ordinal,
overflow, desired size, invalidation cause and visit counts. Inspect the
layout itself for its own measurement and arrangement totals. Reports are
detached and created on request.

[Retaining pixels and text regions](baking.md) builds on this same arrangement.
[Measured text](typography.md) adds intrinsic visuals, optional layout paint,
positive child scale and rectangular clipping. Slots, general pose, gesture
arbitration and virtual collections remain separate follow-on work.
