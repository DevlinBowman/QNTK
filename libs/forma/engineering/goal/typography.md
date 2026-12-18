# Milestone 3 · Measured content and typography

[Forma](../../README.md) · [Layout](structural-layout.md) · [Baking](baking.md) · [Evidence](../progress.md)

## Fitting in two coordinate systems

Use [F.typography](../../forma/standard/text/typography.lua) when a design
fixes line breaks before selecting a display font. `sizes(limits, face)`
creates descending candidates. `choose(fonts, probe, trials)` tries each
font in order, giving its spacing trials one shared scratch table. A probe
returns a plan and whether it fits. On exhaustion the last plan and false
let the caller decide overflow policy. `line(fonts, text, width, height,
mark, project)` supports optional elision and face projection. A
`projector` caches LÖVE fonts by source, rounded physical size and DPI
under one filter and hinting policy.

`F.hstack` and `F.vstack` are aliases for row and column. `center` aligns
on the cross axis, `span` supplies minimum space for the last child and
`reserve` leaves trailing room. `F.panel` centers content. `F.plane` places
children in supplied rectangles. `F.viewport` clips one child. Enable
`scroll_y` to retain the full content height while constraining the width.
The public equivalent is `m:measure(i, nil, "intrinsic")`. Moving the
viewport offset updates placement without remeasuring paragraphs.

## Design test

Follow [Strata's decision rule](../../../strata/engineering/goal/README.md).
Hold Forma fixed when a new application needs vocabulary, a new symbol, a
different hint catalog or a new style. Hold the application fixed when
changing how Forma retains a measurement. Keep evidence separate from intent.

A label needs intrinsic dimensions. The original fixed visual could not
report them. A milestone 2 layout could measure children but could not
paint the result of that same measurement. A separate painter would have to measure again or share mutable
state across mounts. Let visuals measure and let layouts paint their retained
plan. A chart with aligned markers is a second use. The runtime must know
nothing about paragraphs, cards or gameplay.

| Owner | Contract |
| --- | --- |
| Host | Own LÖVE resources, display scale, frame loop and current actions |
| Public authoring | Validate properties, immutable descriptions and compatibility before publication |
| Geometry | Offer constraints, track reads, publish a complete plan or preserve the previous one |
| Standard typography | Resolve source ranges, native metrics, runs, lines, embedded children and fitting |
| Application | Supply typography, annotation vocabulary, art, hint subjects and overflow choices |

## Start with the author

Here a small cost indicator uses an ordinary visual. Replace its draw
function with an existing Image or Quad renderer in the application.

```lua
local F = require("forma")
local Body = F.text:extend { font = love.graphics.getFont(), line_gap = 2 }
local Term = F.span:extend { color = { 0.62, 0.92, 1 } }
local Dot = F.visual {
    width = 12, height = 12,
    draw = function()
        love.graphics.setColor(1, 0.8, 0.2)
        love.graphics.circle("fill", 6, 6, 5)
    end,
}
local Symbol = F.inline:extend {
    body = Dot {}, width = F.em(1), height = F.em(1), align = "middle",
}
local cost = F.span {
    wrap = "none", hover = "cost",
    text = F.rich { "2 ", Symbol {} },
}
local description = F.rich {
    "Spend ", cost, " during the ",
    Term { text = "Main Phase", hover = "phase" }, ".",
}
local ui = F.new()
local label = ui:mount(F.bake(Body {
    width = 180, text = description, hover = "body", action = "activate",
}))
```

Use a string for ordinary copy. `F.rich` freezes an ordered sequence of
strings, spans and inline descriptions. No markup parser runs on ordinary
strings. `F.span` inherits font, color, underline and interaction channels.
Use `:extend` to specialize a span or inline template or promote one use.
`:describe()` returns detached fields. An inline declaration owns a place
in flow. Its body owns drawing and local behavior. Omitted dimensions
preserve intrinsic size. Explicit positive sizes project it at placement,
and `F.em(1)` takes the current Font height. Align to `"baseline"` or
`"middle"` and optionally supply `offset_y`.

Only embedded bodies need visits. `label:child(1)` reaches the symbol.
Supply `F.live(Dot {})` as its body for a loop. The text retains its own
surface. Moving or scaling the symbol projects the same rectangle into
paint, bounds and picking. A new paragraph can reuse mounted children in
the same order by retaining their body declarations. A change in membership
requires a new mount. [Keyed layouts](transitions.md) can retain whole
text visits, while a generated inline population stays ordinal.

## Authored ranges and interaction

A source annotator receives an ordinary string and a range writer. Use
the application's tokenizer and vocabulary. Supply inclusive one-based
UTF-8 byte ranges. Overlaps or split code points reject preparation.
Use explicit nested spans for overlapping designations.

```lua
local function annotate(text, marks)
    for first, last in text:gmatch("()%d+()") do
        marks:apply(first, last - 1, Term, { hover = "amount" })
    end
end
local Counter = Body:extend { annotate = annotate }
local line = Counter { text = "Gain 12 points." }
```

Explicit rich content and source annotation are alternate inputs. Annotate
once before line breaking. An unchanged document may supply multiple
widths. A word split by an ordinary style change remains one word.
Keep a group together with `wrap = "none"`. Preserve explicit newlines,
blank lines and unbreakable words. Soft wrapping consumes the gap at the
break. Do not silently shorten overflow.

After drawing, `ui:hit(x, y)` returns a semantic key, mounted owner and
root-local box. Use `box.occurrence` to distinguish repeated spans with
the same key on this owner and source revision. A wrapped term has
multiple fragments with one occurrence. A whole-body target supplies the
fallback. The action channel remains independently queryable through
`ui:hit(x, y, "action")`. The application resolves the latest hint or
authorized action. Never capture an offer inside a pixel or a prepared run.

## Sizing and fitting

Use `width`, `height`, `padding`, `line_gap`, `align` (left, center or
right) and `wrap` (word or none). The default overflow policy reports
the full measured extent. Explicit `clip` confines paint and hit geometry
to the inner box under translation and positive axis-aligned scales.
Use `ellipsis` for width-limited plain titles. Rich ellipsis, rotated
clipping and general script shaping are outside this contract.

```lua
local fonts = { love.graphics.newFont(16), love.graphics.newFont(14) }
local Title = F.text:extend {
    fit = F.fit { fonts = fonts }, wrap = "none", overflow = "ellipsis",
}
local Stack = F.fit_group { fonts = fonts, gap = 2, policy = "largest_common" }
local block = Stack {
    width = 180, height = 76,
    Body { text = "A full description." },
    Body { text = "A second paragraph." },
}
```

Supply native fonts in preference order, largest first. The first complete
fit wins. The last candidate preserves overflow evidence if every trial
fails. A group chooses one body font for its paragraphs, including component
wrappers. Explicit span fonts retain their identity. A child that ignores
a variant fails with its path. Trial measurements cannot publish geometry.
The selected child may reuse a trial's prepared text.

## Build a measured visual independently

```lua
local Label = F.visual {
    properties = { text = "", font = F.font },
    measure = function(m)
        local font, text = m.props.font, m.props.text
        local width, height = font:getWidth(text), font:getHeight()
        return width, height, { baseline = font:getBaseline() }
    end,
    draw = function(c, region, plan)
        love.graphics.setFont(c.font)
        love.graphics.print(c.text, 0, 0)
        region("caption", 0, 0, c.width, c.height)
    end,
}
```

[Standard text](../../forma/standard/text/init.lua) builds a layout with
these same capabilities. The public additions solve distinct problems.

| Public operation | Lifetime and responsibility |
| --- | --- |
| `F.property { type, check, default, normalize }` | A shared descriptor owns validation and optional normalization. Reuse it on both sides of a binding. A declared `accepts` scalar type promises full-range compatibility. |
| `F.font`, `F.color`, `F.content` | Borrow a Font, capture immutable RGBA, or accept a string or rich content value. A plain string binding can feed content. |
| `F.record(name, methods, call)` | Return a publisher and a private reader. The publisher accepts owned data and an optional inspection report. Only the owner has the reader. Treat published data as immutable. |
| `measure(m)` | Return intrinsic width, height and an optional plan. The host supplies the same constraints for a visual or a layout. Explicit dimensions take precedence. |
| `draw(c, region, plan)` | Paint the selected plan in local coordinates. The layout's own paint precedes its children. Treat the plan as read-only. A plain visual still needs only its original draw callback. |
| `populate(props)` | At mount derive anonymous child declarations from resolved content. The layout checks membership through `m:declaration(i)` on subsequent solves. |
| `m:probe(i, variant)` | Trial a child under an immutable variant. Pass the chosen variant to `m:measure(i, w, h, variant)`. A consumer reads `m.variant`. Child measurement still publishes once. |
| `a:place(i, x, y, sx, sy)`, `a:clip()` | Project an inline body at positive scale and optionally confine the whole layout to its content box. |
| `visit:measurement()` | Query the detached plan or the owner's public report without executing the renderer. |

## Retention and invalidation

- Source, annotator identity and `vocabulary_revision` determine annotations.
- Font identity and `font_revision` determine advances. Increment revisions
  for opaque external changes, including mutation of a borrowed font.
- Width, height, inline dimensions, candidate family, spacing, wrapping,
  alignment and overflow determine line placement. A width change can reuse
  the same advances. Mixed colors sharing a font use native colored runs.
- Text color changes repaint. A host hover overlay, new tooltip contents or
  a changed action leave prepared text intact. Canvas DPI belongs to baking.
- `F.text_stats()` counts document, metric and flow preparations across the
  library. `ui:stats()` counts committed layout work, probes and paint per
  mount. Inspection creates copies only on request.

## Acceptance

1. Measure a plain and an independently authored label. Place a meter below.
   Wrapped height must move it. A color change must do zero font work.
2. Reflow at a new width without annotating again. Preserve blank paragraphs,
   whitespace, UTF-8 boundaries and complete words. Expose overflow.
3. Split a phrase at a wrap. Both visible pieces identify one occurrence.
   A repeat has its own occurrence. Hover and action are independent.
4. Keep an icon with its amount. Align mixed font baselines. Animate one
   embedded child while the prepared prose stays baked.
5. Fit a title and multiple paragraphs with bounded native font choices.
   Report failed fits. Keep a changed tooltip independent of typography.
6. Translate through 120 frames. Exercise 120 settled cards for 120 frames,
   edit one and compare with a fresh mount. Count actual callbacks and
   native metric calls separately from frame timings and retained storage.
7. Compare native output, retained targets and state isolation. Exercise
   original Quali terminology, costs and overflow through a separate adapter.
