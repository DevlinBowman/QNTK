# Baking a face while keeping its text interactive

[Layouts](structural-layout.md) · [Work counts](../audit/layout-work.md) · [Implementation evidence](../progress.md)

Forma retains layout automatically. Use `F.bake` once on a definition or
declaration whose pixels can be reused. Wrap animation in `F.live` when
it needs to run inside a baked composition. Both preserve the original
authoring surface, bindings, child order, part names and specialization.

## Mark the words where they are drawn

```lua
local F = require("forma")
local g = love.graphics
local Rules = F.visual {
    width = 180, height = 32,
    properties = { word = "Guard" },
    draw = function(c, region)
        local font = g.getFont()
        local prefix = "Gain "
        local x = 4 + font:getWidth(prefix)
        g.setColor(1, 1, 1, 1)
        g.print(prefix, 4, 4)
        g.print(c.word, x, 4)
        region("keyword", x, 4, font:getWidth(c.word), font:getHeight())
        region("ability", 4, 4, c.width - 8, font:getHeight(), "action")
    end,
}
local Face = F.bake(F.component {
    body = F.column {
        padding = 8,
        F.part("rules", Rules {}),
    },
})

local ui = F.new()
local card = ui:mount(Face {})
local rules = card:part("rules")

function love.draw()
    g.push("all")
    g.translate(24, 18)
    ui:draw()
    local x, y = g.inverseTransformPoint(love.mouse.getPosition())
    local key, owner, box = ui:hit(x, y)
    if key == "keyword" and owner == rules then
        g.setColor(1, 1, 1, 0.25)
        g.rectangle("fill", box.x, box.y, box.width, box.height)
    end
    g.pop()
end
```

The native font supplies each printed span's dimensions. The highlight draws
after the face. Hovering, moving away or changing an available action costs
no text measurement or face repaint. Use multiple rectangles with the same
key for wrapped text. Set `rules:set("word", "Rush")` to change the print.
The next draw updates its pixels and anchors together.

`region(key, x, y, width, height, channel)` records a rectangle relative
to the visual's origin, limited to the visual bounds. The default channel
is `"hover"`. Last drawn wins within each channel, with left and top edges
included and right and bottom excluded. Supply local coordinates explicitly
if the visual performs additional transforms. The application owns any host
clip and maps the pointer into UI space using the same LÖVE transform.

`ui:hit(x, y, "action")` returns a key, the mounted visual and detached
root-local bounds, or no result. Resolve the current offer by visual and
key at the time of input. An unavailable offer leaves hover intact. Never
store a route, permission, callback or live record inside a rectangle.
A newly mounted, invalidated or failed presentation yields no hits until
a successful draw. Two recent point/channel queries, including misses,
are reusable until geometry or region contents change.

This follows Quali's capture of local hint anchors (`quali/ui/love/cards/designs/display_capture.lua`)
and current ability rebinding (`quali/tests/suites/ui/cards/love_full_inspector_cache.lua`).
See the [headless checks](../../tests/features/layout/regions.lua) for two cards with
the same words, different identities and overlapping hover and action regions.

## Decide what changes together

- One settled panel can be a single bake. A hit on that cache draws one
  Canvas and skips the entire subtree. LÖVE still composites each frame.
- If cards change independently, bake each card. A moving row reuses their
  local pixels. Nesting one bake inside another also invalidates the outer
  composite when the inner pixels change.
- For a loop inside a baked screen, mark its definition `F.live`. At mount,
  Forma separates static siblings along that path while preserving draw
  order. Only the live portion draws every frame. For a stepped animation,
  a separately baked visual with a frame property can instead reuse each
  frame until the index changes. The host owns time.
- An ordinary visual remains live. This keeps arbitrary LÖVE functions
  that read external state working by default. For a baked visual, read
  changing inputs from properties. For opaque changes such as replacing
  an external font, call `rules:invalidate_paint()` or expose a revision
  property read by the visual.

## Lifetime and limits

Each baked visit owns at most one Canvas. It allocates on the first draw,
reuses storage for same-size changes, and replaces storage on size or target
DPI changes. A capture starts transparent and replays using premultiplied
alpha. A failed capture is never replayed. Known layout overflow or empty
bounds fall back to direct drawing. Keep custom drawing inside its declared
size and set any required graphics state explicitly. Effects that need the
destination pixels should stay live.

Mounting a new root releases old Canvases. `ui:release_bakes()` drops them
early while preserving geometry. Inspect `canvases`, `pixels`, `bakes`,
`reuses`, `paints` and `picks` in `ui:stats()`. Pixels count allocated
texels, excluding driver overhead. There is no cross-mount asset pool,
eviction budget, gesture dispatch or automatic detection of arbitrary
external changes yet. Keep large collections bounded by the visible set.
