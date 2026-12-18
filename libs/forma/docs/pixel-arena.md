# Pixel art and projected boards

Run `love examples/forma/lantern_court` from the QNTK root. In Lantern Court, click a
tile or use arrows and Enter to relocate the courier. Press P to change the floor
palette. Resize to check the letterboxing. The [scene](../../../examples/forma/lantern_court/scene.lua)
keeps the floor, two highlights and the blinking courier independent. All its
[artwork](../../../examples/forma/lantern_court/art.lua) is editable Lua.

## Existing images

```lua
local F = require("forma")
local catalog = F.assets { name = "village" }
local portrait = catalog:image("keeper", { path = "keeper.png", pixel = true })
local ui = F.new { resources = F.resources { graphics = love.graphics } }
local face = ui:mount(F.pixel_image {
    source = portrait, width = 80, height = 64, anchor_y = 1,
})
```

The catalog sets nearest minification and magnification on owned pixel textures.
An explicit filter overrides that default. A borrowed native texture keeps its
existing settings. The host owns its filters and lifetime.

`F.pixel_image` and `F.pixel_sprite` start with `fit="contain"` and pixel alignment
enabled. Containment takes the largest whole physical scale that fits. Cover
rounds up. Both use the active canvas DPI and account for uniform scaling and
translation. A 16-pixel icon in a 24-unit box can use 3 physical pixels per
source pixel on a 2× screen. At 1× the same box fits 1 physical pixel per
source pixel. Set `fit="stretch"` only when independent axis scaling is wanted.

If even one physical pixel per source pixel cannot fit, containment preserves
fractional downscaling. Detail can be lost. With nonuniform scale, rotation or
shear the host transform can prevent square, axis-aligned pixels. Use
`F.pixel_bake(body)` for a stable subtree whose own cached canvas should
use nearest sampling and a snapped replay origin. Ancestor canvases also
need nearest sampling if the entire composition will be magnified.

For custom draws, `F.pixels.dpi(g)`, `snap(value,g)`, `origin(x,y,g)`,
`multiple(scale,g)` and `fit({x=x,y=y,w=w,h=h},sourceW,sourceH,g,cap)` expose
the same policy. The last helper returns centered local x, y and scale.
`snap` uses DPI only. Use `origin` for a transformed coordinate pair.

## Optional motion grids

Require `forma.standard.pixels.motion` only in a renderer that wants quantized
movement and rotation. Pass the logical pitch from `F.pixels.fit`, the same
source dimensions including any padding, and a drag pose in root coordinates.

```lua
local motion = require("forma.standard.pixels.motion")
local _, _, pitch = F.pixels.fit(box, w, h, g)
local x, y, width, height, transform, steps =
    motion.project(pose, box, w, h, pitch, g, "fine")
```

The returned rectangle is centered at `x,y`. Draw it axis-aligned using the
returned width and height. Prepend `motion.shader` to the fragment shader,
send `transform` to `pixelMotion`, and use `sourcePixel(localUV, size, offset)`
to address one source texel per sample. Use nearest sampling at texel centers.
Offsets are in destination samples. An outline one source pixel thick spans
`steps` samples. Reset `pixelMotion` to four zeros for stationary draws.

- `"native"` (default) uses one sample per source pixel.
- `"fine"` uses two samples per axis, limited by physical resolution.
- `"screen"` uses one sample per physical target pixel, including DPI.

Fine and Screen expect uniform axis-aligned scaling. At odd magnifications,
Fine steps round to physical pixels. Attach `motion.stabilize` to a drag
recipe to prevent small reversals at a rounding boundary. These options
affect rendering only. See the [motion tests](../tests/features/pixels/motion.lua).

## Authoring small icons

```lua
local Spark = F.pixelart {
    palette = { g = {1,.7,.1}, w = {1,1,.9} },
    rows = { "..g..", "..w..", "gwwwg", "..w..", "..g.." },
}
local icon = ui:mount(Spark { width=30, height=30 })
icon:set("palette", F.palette { g={.3,.6,1}, w={.8,1,1} })
```

Rows use one byte per ink with a transparent dot by default. Set `empty` to use
another marker. A palette uses normalized RGB or RGBA colors. Changing one
visit's palette leaves its siblings alone. All inks across all frames must be
present. For animation use `frames={{rows=...},{rows=...}}` with equal source
dimensions. Set `frame` directly or use `F.frames` in the full distribution.

Use `draw=function(p) ... end` after the rows, or supply just width, height
and draw. Authoring runs once per frame definition. Coordinates begin at zero.
Use `p:dot(x,y,ink)`, `p:line(x1,y1,x2,y2,ink)`, `p:rect(x,y,w,h,ink,outline)`,
`p:polygon({x1,y1,x2,y2,...},ink,outline)`, `p:stamp(rows,x,y,empty)` or
`p:texture(quad,rows,empty)`. Use nil ink to erase. Each location retains its
last ink and is painted once. Quad texture mapping assumes an ordered convex
top-left, top-right, bottom-right, bottom-left perimeter.

## Sprite sheets and Aseprite

```lua
local actor = catalog:sheet("walk", {
    image = { path="walker.png", pixel=true },
    frames = { width=24, height=32, columns=4, count=8, duration=.1 },
})
local visit = ui:mount(F.pixel_sprite {
    source=actor, width=96, height=128, anchor_x=.5, anchor_y=1,
    pivot_x=12, pivot_y=32,
})
local player = F.player(ui)
local walk = actor:clip { order={1,2,3,2}, durations={.15,.08,.15,.08}, loop=true }
player:play(walk { target=visit }, { owner=visit })
```

Advance the player with elapsed seconds. A source pivot is expressed in untrimmed
source pixels. Its destination is the normalized box anchor. The pivot stays in
place when flipping horizontally or vertically. The draw is clipped to the box,
so allow enough room on each side. Use `spacing_x` and `spacing_y` for regular
gutters. For packed sheets provide one `frames.regions` entry per frame with x,
y, w, h, optional offset_x and offset_y, and optional duration in seconds.

For existing exports, pass the decoded **JSON array** and matching PNG to
`local sheet,tags = F.aseprite(catalog,"actor",{path="actor.png",pixel=true},data)`.
Use `local walk = sheet:clip(tags.walk)` for the named range. Tag ranges become
one-based, durations convert from milliseconds, and the importer preserves trim.
It rejects rotated packing and nonuniform source canvases. It does not open the
Aseprite application, decode JSON, or parse native project files. Playback needs
the full profile. Frame selection and rendering work in every profile.

## Projected arenas

```lua
local board = F.grid.arena {
    rows=5, columns=6, width=240, height=120,
    top_width=.75, top_depth=.55,
}
local floor = board:paint {
    palette = { a={.25,.5,.6}, b={.15,.3,.4}, edge={.08,.13,.2} },
    fill = function(s) return (s.x+s.y)%2==0 and "a" or "b" end,
    border = "edge",
}
local view = ui:mount(board:view {
    width=960, height=540, integer=true,
    layers = {
        F.pixel_bake(floor),
        F.part("cursor", board:highlight { color={1,1,.5}, outline=true }),
        F.part("actor", board:piece { spot="3:3", body=Spark {width=10,height=10} }),
    },
})
ui:draw()
local key = ui:hit(mouseX,mouseY,"arena")
view:part("cursor"):set("spot",key or "")
if key then view:part("actor"):set("spot",key) end
```

Use `F.grid.arena {layout=layout}` to import a projected board. Supply
`rows`, `columns`, `width`, `height` and a `spots` array. Each spot has
`x`, `y` and a `polygon` of four ordered coordinate pairs in a flat array. This copies its projected polygons, dimensions and visual scales. The
default local origin is layout.left, layout.top. For projections extending beyond
those bounds pass origin_x, origin_y, width and height for the containing rectangle.
Rebuild the snapshot when the supplied projection itself changes. Resize the view
when only the display size changes. Standalone boards default to a rectangular
grid. A `project(x,y)` callback can transform generated corners.

The x coordinate indexes depth and y indexes columns. A key such as `"2:3"`
is a location only. The game continues to supply movement, eligibility, occupancy,
effects and rules. Use `board:spot(x,y)`, `board:pick(localX,localY)`,
`board:ground(x,y,u,v)` and `board:anchor(x,y,edge)` for local geometry. Edges
accept up, right, down, left or center. Pick through `ui:hit` or
`F.pointer(ui,"arena")` after drawing for transformed and clipped views.
Refresh the pointer after each draw. The same channel supports `F.navigation`.

A paint layer can restrict `cells` to an array of supplied locations. Use a
`tile=function(p,spot,quad,pitch) ... end` callback to paint a pattern or stamp
a texture onto the projected corners. `pitch` is the number of board units per
art pixel. Static groups use `board:pieces(items)` in the supplied draw order.
A movable `board:piece` accepts a spot key, child body, edge, anchor_x, anchor_y,
dx, dy, scale and optional perspective scaling. Change its `spot` to preserve
the child visit. Empty keys hide highlights. Keep the floor independently baked
so moving a highlight or a piece does not redraw the floor.

The [headless parity suite](../tests/features/arena/board.lua) compares generated and
imported geometry, facing anchors and picks against a [fixed projection](../tests/support/arena_projection.lua).
The [native check](../tests/native/pixels/main.lua) samples real 1× and 2×
canvases, mirrored trim placement, pixel edges and the interactive example.
