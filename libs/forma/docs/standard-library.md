# Forma standard library

The [Switchboard puzzle](../../../examples/forma/switchboard/game.lua) is a complete small integration.
Run `love examples/forma/switchboard` from the QNTK root. Turn on all five switches.
Each press also flips its neighbors. Tab moves forward, Shift-Tab moves back, and
Space or Enter activates the focused switch. The name field exercises the input method.

## First control

```lua
local F = require("forma")
local ui = F.new()
local kit = F.controls { font = love.graphics.getFont() }
local sound = kit:toggle {
    id = "sound", label = "Sound", value = true,
    changed = function(enabled) print(enabled) end,
}
local root = ui:mount(F.column { padding = 8, sound.body })
sound:bind(root:child(1))
local input = kit:input(ui)

function love.draw()
    ui:draw()
    input.nav:indicator { color = {1,1,1}, width = 2 }
end
function love.mousepressed(x,y,b) if b == 1 then input:press(x,y) end end
function love.mousemoved(x,y) input:move(x,y) end
function love.mousereleased(x,y,b) if b == 1 then input:release(x,y) end end
function love.keypressed(key)
    local down = love.keyboard.isDown
    input:key(key,down("lgui","rgui","lctrl","rctrl"),down("lshift","rshift"))
end
```

Keep one kit and router per UI. Every widget supplies a declaration in `.body`.
Bind the widget to its mounted visit before drawing. Create a fresh widget for each
simultaneous occurrence. Use stable, nonempty string IDs. Route coordinates in UI
space. Cancel capture with `input:cancel()` when the window loses focus.

The kit accepts `background`, `color`, `accent`, `hover`, `font` and `fit`.
Pass `fit = F.fit { fonts = {large, medium, small} }` for automatic label sizing.
The first candidate that fits wins. A button's `content` accepts any declaration.
A control or kit can replace the face with `draw(context, kind, borrow, state)`.
The painter gets the same pressed, hovered, disabled, selected and focused state as
[F.button](using-components.md). Child content is painted after the face.

## Controls by behavior

| Kit methods | Options and actions |
| --- | --- |
| `button`, `iconbutton` | Supply `label` or `content` and a `clicked(widget)` callback. |
| `checkbox`, `toggle` | Boolean `value`, `changed(value, widget)` and `:set(value)`. |
| `slider`, `colorpicker` | A slider uses `min`, `max`, `step` and arrow keys. The picker uses three RGB sliders with a swatch. Channels are 0 through 1. |
| `textfield`, `textarea`, `numberfield` | Use `value`, `placeholder`, `limit`, `validate(text)`, `changed` and `submit`. Number fields publish only in-range numbers. Enter restores the last accepted value for an incomplete draft. |
| `radiogroup`, `listbox`, `segmented`, `dropdown`, `combobox` | Supply `items = {{id="a",label="Alpha"},{id="b",label="Beta"}}`. Set `value` to an ID. Call `:choose(id)` or route input. Dropdown choices expand inline. Typing filters combo choices. |
| `multiselect`, `tree` | Multiple selection uses a set such as `{a=true}`. Branches contain nested `children` with unique IDs. Choosing a branch toggles expansion. |
| `panel`, `scroll` | Pass a single `content` declaration. A bound scroll view exposes `.controller`. |
| `tabs`, `accordion` | Each item adds `content` and optional `bind(visit)`. Only the open page stays mounted. Store persistent data in the host. |
| `splitpane`, `window` | Supply `width` and `height`. Use `first`, `second` and a divider `value` for a horizontal split. Window `content` resizes with its lower-right grip. |
| `modal`, `popover` | Supply `base`, `content` and optional `bind(visit)`. Use `:show(input)` and `:hide()`. Popovers accept x and y. Modal focus is confined to content until dismissed in stack order. |
| `tooltip`, `contexthint` | Supply `text`, call `:point(over)` on hover changes and `:advance(dt)` in seconds. Place the hint through the host layout. |
| `toast`, `notification`, `badge`, `validation` | Use `:show(text)` or `:hide()`. Timed messages need `:advance(dt)`. Toasts default to three seconds. |
| `progress`, `spinner` | Set progress from 0 to 1. Advance the spinner with elapsed seconds. Pass `reduced_motion=true` to hold its pose. |

## Editing and accessibility

Route `love.textinput` and `love.textedited` to the matching router methods.
The [example host](../../../examples/forma/switchboard/main.lua) enables the system input method
while editing. A clipboard is opt-in. Supply `clipboard = {read = readText, write = writeText}`
using host functions for ordinary editable content. Neither the editor nor its tests
read the system clipboard by default.

`F.editor` also works without a kit. Pass `text`, `multiline`, `limit` and optionally
`history` (100 by default). Bind to a mounted `F.textfield` or `F.textarea`.
Use `:select(anchor, caret)`, `:selected()`, `:value()`, `:undo()` and `:redo()`.
Offsets count Unicode code points from zero. Combining marks and joined emoji
can span multiple cursor steps. Lines break at explicit newlines. Preedit text
is separate from committed text. Validation and change callbacks run only on edits.

Use `input:gamepad(button)` for D-pad, A and B. `F.gamepadKey(button)` exposes the same translation used by control routing and navigation to host applications. `input:semantics()` returns visible
action labels, roles, values, descriptions, bounds and focus in traversal order.
An application can publish these through its platform adapter. A custom focus
indicator can use `input.nav:indicator {draw = function(region) ... end}`.
The library does not install a platform screen reader bridge.

## Relative layout

```lua
local content = F.flex {
    width = 960, height = 48, gap = 8, align = "center",
    tracks = { 180, {basis = F.fr(1), min = 80}, F.percent(25) },
    sidebar, main, inspector,
}
local grid = F.grid {
    width = 640, height = 320, gap = 8, row_gap = 4,
    columns = { F.auto, F.fr(1), F.fr(2) }, rows = { 36, F.fr(1) },
    children = cells,
}
```

Declare tracks on the parent in child order. Numeric tracks are fixed.
`F.auto` reads intrinsic size. `F.fr(n)` distributes remaining space, while
`F.percent(n)` uses the full inner span. Supply `viewport_width` and
`viewport_height` to use `F.vw(n)` and `F.vh(n)`. Update those numeric
properties on host resize. A track accepts `basis`, `min`, `max`, `margin`,
`grow` and `shrink`. An explicit allocation overrides the child's resting
extent on that axis. Give scroll views finite space on both axes.

Use `direction="column"` for vertical flex lines. `wrap=true` breaks a line
before distributing its remaining space. Alignment accepts start, center
and end. Justification also accepts between and around. `gap` separates
items and `line_gap` separates lines. Use `padding` on the container.
Existing rows, columns and adaptive grids retain their original contracts.

## Scrolling and touch

`F.scroll` wraps one body. Set `axis` to vertical or horizontal, give the
view an ID and choose `scrollbar="auto"`, `"always"` or `"none"`.
`F.scroller(visit, options)` drives a mounted standalone view. With a
kit view, route `input:wheel(x,y,delta)` and the router passes unused motion
to an enclosing view. Mouse presses on the thumb capture until release.
Pass one scrolling finger through `touchpressed(id,x,y)`,
`touchmoved(id,x,y,dt)` and `touchreleased(id,x,y)`. Suppress duplicate
touch-generated mouse callbacks. For momentum enable `momentum=true`
and call `controller:advance(dt)` each update.

Call `controller:key(key)` for Home, End and paging, or
`controller:reveal_visit(visit)` for an offscreen descendant. Virtualized
rows use `controller:window(items,pitch,key,build)` on a keyed column.
Refresh that window after scrolling, resizing or changing membership.
Use `:reveal(start,size)` before mounting an offscreen row.
See [virtual rows](../tests/features/input/devices.lua) and [nested views](../tests/features/controls/scrolling.lua).

`F.touch()` handles separate multi-touch gestures. Pass absolute seconds to
`:press`, `:move` and `:release` after the ID and coordinates. A transform
reports incremental scale, rotation in radians and centroid motion.
For a stationary hold, sample the current position during updates.
The host chooses which target owns a gesture and when to cancel it.

## Artwork

`F.image` and `F.sprite` accept `fit` values stretch, contain, cover, native,
tile and scale_down. Set `anchor_x` and `anchor_y` from 0 to 1, plus `tint`,
`opacity` and optional `pixel=true` for integer enlargement and rounded origins.
`F.panel` accepts `top_left`, `top_right`, `bottom_left` and `bottom_right`
as independent overrides of its radius.

```lua
local frame = F.ninepatch {
    source = asset, width = 240, height = 60,
    insets = { 8, 6, 8, 6 },
}
```

Insets run left, top, right, bottom. For a bordered Android-style PNG pass
`insets = F.patch_marks(imageData)` and the matching untrimmed image asset.
The parser reads multiple top and left stretch runs, skips the one-pixel border
and leaves content padding to the layout. Quads retire with the shared image.
For background blur, wrap the supplied backdrop in
`F.layer {body = backdrop, material = F.blur(1)}` with a managed resource pool.
The shader samples only that layer. Foreground controls stay independent.

## Shipping a subset

Run `sh tools/package.sh forms /path/to/new-directory` from the Forma
directory. Choose `core` for rendering, layouts, navigation and text display,
`forms` to include interactive controls, editing, scrolling and touch,
or `full` for the complete library including playback and [optional prefabs](prefabs.md). Every distribution
exports `require("forma")`. The destination must be new. Keep each application's
asset handles, definitions and controllers within one distribution.

Run `luajit tests/run.lua` or `lua tests/run.lua` for headless checks.
`love tests/native/standard` opens one short-lived window and samples real
canvas pixels for the puzzle, text input, clipping, stretch artwork and blur.
