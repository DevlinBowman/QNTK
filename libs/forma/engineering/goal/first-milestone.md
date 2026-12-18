# Milestone 1 · Build a Forma component in Forma

[Current goal](README.md) · [Authoring contract](authoring.md) · [Evidence](../progress.md)

**Implemented · [Acceptance evidence](../progress.md).** The first standard
component is `F.meter`, which a LÖVE developer can
recreate, specialize and replace using only the same public API. The component
is the first client of that API. No resolver, renderer or inspector may branch
on the name `meter`, `bar` or `value`.

## Start with a drawing function

Keep this ordinary function independent of Forma. The standard library supplies
the adapter below. The test application must also be able to draw the function
directly before or after a Forma draw.

```lua
local function draw_meter(x, y, width, height, value)
    love.graphics.setColor(0.15, 0.15, 0.15)
    love.graphics.rectangle("fill", x, y, width, height)
    love.graphics.setColor(0.3, 0.8, 0.4)
    love.graphics.rectangle("fill", x, y, width * value, height)
end
```

## Assemble the standard component

The following factory receives only the public constructors. Packaging its
result as `F.meter` is the sole difference between the bundled version and a
copy defined by an application. The visual supplies drawing. The component
supplies defaults, bindings and one replaceable public part.

```lua
local function define_meter(F)
    local P = F.props
    local Fraction = F.number { default = 1, min = 0, max = 1 }

    local Bar = F.visual {
        properties = { value = Fraction },
        draw = function(c)
            draw_meter(0, 0, c.width, c.height, c.value)
        end,
    }

    return F.component {
        properties = { value = Fraction },
        width = 160,
        height = 12,
        body = F.part("bar", Bar {
            width = P.width,
            height = P.height,
            value = P.value,
        }),
    }
end
```

For this slice, width and height are ordinary fixed dimensions supplied by
Forma. The body occupies the root at local origin. Bindings refer to the
enclosing component. Both consumers share the same fraction contract. The
component owns the changing value and the bar reads it.

## Use it from an application

```lua
local F = require("forma")
local Compact = F.meter:extend { width = 80, height = 6 }
local regular, small = F.new(), F.new()
local a = regular:mount(F.meter { value = 0.75 })
local b = small:mount(Compact { value = 0.5 })

function love.draw()
    regular:draw()
    love.graphics.push()
    love.graphics.translate(0, 20)
    small:draw()
    love.graphics.pop()
end

local function change_small()
    b:set("value", 0.25)
    return b:part("bar"):property("value")
end
```

Two independent roots let the host position both meters with LÖVE before
general layout exists. The application or test calls `change_small` between
draws. A successful `set` updates a writable instance property and resolves
its dependent values before the next read or draw. A rejected write leaves
the last valid values intact. A bound child input cannot become a second
writer. The parent remains the edit point.

## Replace the drawing without rebuilding the component

```lua
local Ticks = F.visual {
    properties = { value = F.number { default = 1, min = 0, max = 1 } },
    draw = function(c)
        local step = c.width / 8
        for i = 1, math.floor(c.value * 8) do
            love.graphics.rectangle("fill", (i - 1) * step, 0, step - 1, c.height)
        end
    end,
}

local Segmented = Compact:extend {
    parts = { bar = F.replace(Ticks) },
}
```

The application supplies this visual independently. Use it with the compact
fixture's dimensions. Compatibility follows from the accepted inputs and
drawing capability, even though the two fraction descriptors were authored
separately. All three bindings survive replacement.

## Build in this order

1. **Define and describe.** Implement callable visual and component definitions,
   scalar defaults, bounded numbers, fixed dimensions, one named body part and
   direct `F.props` references. Describe the public contract before mounting.
2. **Compose and specialize.** Apply overrides without mutating the base.
   Support `:extend` on definitions and declarations, public part patches and
   `F.replace`. Validate names, ranges and retained bindings as early as possible.
3. **Mount and inspect.** Isolate each visit's storage. Resolve the body, expose
   `:part`, `:property` and `:explain`, and propagate a single instance write.
   Pure Lua tests cover these steps without a graphics context.
4. **Draw through LÖVE.** Invoke the visual in local coordinates within the host
   transform. Preserve surrounding graphics state, including on failure. Exercise
   the draw calls with a recording fixture. Verify native drawing separately.
5. **Prove parity.** Run the same cases against `F.meter` and a separately loaded
   application copy of `define_meter(F)`. The copy imports only Forma's public
   entry point. Change its bar without editing the standard component or runtime.

## Acceptance checks

| Case | Independent expected result |
| --- | --- |
| Two sizes | First draw fills 120 of 160 units at height 12 and 40 of 80 at height 6. The second root respects the host's translation. |
| One write | After `change_small()` the compact fill is 20 units. The regular fill stays 120. A second draw without changes produces the same calls. |
| Reuse | Mount one declaration twice. Set one instance to zero. The other instance, original declaration and next mount keep their initial values. |
| Promotion | Extend `F.meter { value = 0.75 }` with width 80. Its default fill is 60. Explicitly supplying 0.5 produces 40. |
| Part patch | Patch the bar's height to 4. Its value still tracks the parent. The original bar remains 12 high. |
| Replacement | Segmented at 0.5 draws four ticks and at 0.25 draws two. A visual missing `value` fails at specialization with the part path and missing input. |
| Failure | Reject `value = 1.5`, a misspelled property and a write to the bound bar. Preserve the valid frame and report the responsible declaration. |
| Inspection | Before mount, discover the fraction bounds and named part. After the write, trace the bar's 0.25 to its parent binding and instance override. Inspection changes nothing. |
| Host isolation | Set a distinctive color and transform in LÖVE. Verify both survive normal drawing and a throwing visual. Check that mounting leaves application callbacks untouched. |

Record the executable cases and observed results in [progress](../progress.md).
A recording fixture establishes command and state-handling behavior. Mark native
graphics verification separately until exercised in LÖVE.

## Deliberately later

The [gallery](authoring.md#compose-an-entry) adds ordered siblings, slots, text
measurement and input. Defer general layout, styles, gesture recognition, animation,
virtualization, a visual editor and Quali integration. Add them against the same
definition and inspection contracts as their own examples demand.
