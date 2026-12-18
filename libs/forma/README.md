# Forma

Forma is an experimental Lua library for composing interfaces in LÖVE.
Use the same public API to define a visual, a component or a layout.
Forma retains geometry between edits. You can opt a stable subtree into
pixel reuse and keep animation and hover independent.

[Source guide](forma/README.md) · [Runtime behavior](#find-a-runtime-behavior) · [Design and audits](#engineering-guides-and-historical-audits)

The [standalone picker](tests/features/input/actions.lua) binds ordinary items to
`F.selection` with `items`, `locate`, `publication`, `activate` and optional
`preview` callbacks. `locate(item)` returns source, target and an optional
choice key. For arbitrary depth return a dense ordered array of keys instead.
A one-key path activates immediately. Each longer path advances one step
per activation. Duplicate paths and terminal prefixes are ambiguous.
Update the publication identity when replacing the list.
`F.selectionInput` adds focus, key mapping and optional commands.
`F.actionRouter` routes devices to mounted action regions. The full profile
offers `F.screen(layout, profile, publication)` for a scaled viewport and
`F.bindEvents(love, currentScreen)` for physical events and updates.

Use [whole-button targets](engineering/goal/interaction.md#whole-button-targets)
to give a label, icon or group the full row as its hit area. A picker can
request selection on entry while ordinary choices wait for a press.

[Building and inspecting a retained interface](docs/using-components.md) covers slots,
responsive and virtualized grids, input routing, state painters, structural motion,
shared canvases and invalidation history.

## Standard library

The [standard library guide](docs/standard-library.md) covers the optional control
kit, relative layout, UTF-8 editing, focus, scrolling, touch gestures, scalable artwork
and smaller distributions. The [Switchboard example](../../examples/forma/switchboard/game.lua)
connects a playable puzzle to the kit and owns its input callbacks.

## Prefab library

The [optional prefab library](docs/prefabs.md) provides spatial references,
drag effects and replaceable playback recipes. Import `forma.prefabs.spatial`
or `forma.prefabs.motion` explicitly in the full distribution. The
[effects catalog](docs/effects.md) includes `forma.prefabs.visual` and a
searchable list of defaults. Run `lua tools/prefabs.lua fall` here.

## Pixel art and arena grids

The [pixel and arena guide](docs/pixel-arena.md) covers device-pixel sizing,
palette art, sprite pivots, trimmed Aseprite exports, texture projection and polygon
picking. From the QNTK root, run `love examples/forma/lantern_court` for [Lantern Court](../../examples/forma/lantern_court/scene.lua).
Click a tile to move the courier and press P to change the palette.

## Use the meter

Place [forma.lua](forma.lua) and the [forma directory](forma/) together at the
root of a LÖVE project. The application owns the callbacks and positioning.

```lua
local F = require("forma")
local ui = F.new()
local Compact = F.meter:extend { width = 80, height = 6 }
local meter = ui:mount(Compact { value = 0.5 })

function love.draw()
    love.graphics.push()
    love.graphics.translate(24, 24)
    ui:draw()
    love.graphics.pop()
end

function love.keypressed(key)
    if key == "space" then meter:set("value", 0.25) end
end
```

Read `Compact:describe()` before mounting or call `meter:part("bar"):explain("value")`
to follow the live binding. The fraction accepts 0 through 1. Each UI has one
root. Mounting another declaration replaces the displayed root.

From this directory run `lua tests/run.lua` or `luajit tests/run.lua` for the
headless checks. Add `--examples` in the QNTK checkout to exercise Switchboard
and Lantern Court. The separate `love tests/native/runtime` check opens a small window,
samples a canvas, prints the result and exits.

## Compose and retain a screen

```lua
local F = require("forma")
local Small = F.meter:extend { width = 80, height = 6 }
local Readout = F.row { gap = 8, F.meter {}, F.part("reserve", Small {}) }
local ui = F.new()
local screen = ui:mount(F.bake(F.column {
    Readout,
    F.live(F.meter { value = 0.5 }),
}))
local box = screen:part("reserve"):bounds("root") -- x = 168
```

Call `ui:draw()` each frame. The first row becomes one LÖVE Canvas.
The lower meter keeps drawing directly. A write to `reserve.value` refreshes
the row's pixels while reusing its layout. A width change also updates
placement. Inspect `ui:stats()` or `screen:part("reserve"):explain_bounds()`
on demand. See [baking and live text regions](engineering/goal/baking.md)
for a working example with individual words.

## Share a family across screens

```lua
local Menu = F.package {
    name = "game.menus",
    defaults = { height = F.number { default = 36, min = 1 }, ink = F.color },
    initial = { ink = { 1, 1, 1, 1 } },
}
Menu:export {
    Label = F.text:extend { height = Menu.values.height, color = Menu.values.ink },
    List = F.vstack:extend { gap = 4 },
}
local game = F.scope { packages = { Menu } }
local localMenu = game:extend { [Menu] = { ink = { 1, 0.8, 0.7, 1 } } }
local ui = F.new { name = "settings", scope = localMenu }
local root = ui:mount(Menu.List { Menu.Label { text = "Display", font = love.graphics.getFont() } })
game:update { [Menu] = { height = 38 } }
local readers = game:impact(Menu.values.height)
localMenu:inherit(Menu.values.ink)
```

[Package contracts](engineering/goal/packages.md) describe local pins and
publication. The [scope tests](tests/features/authoring/package_scopes.lua) demonstrate local overrides.

## Measure and bake text

```lua
local F = require("forma")
local Body = F.text:extend { font = love.graphics.getFont(), line_gap = 2 }
local Term = F.span:extend { color = { 0.6, 0.9, 1 } }
local ui = F.new()
local label = ui:mount(F.bake(Body {
    width = 160,
    text = F.rich {
        "Read the ",
        Term { text = "field guide", hover = "guide" },
        " before continuing.",
    },
}))
local height = label:bounds().height
```

Call `ui:draw()` in the host and `ui:hit(x, y)` with a root-local point.
Each visible fragment of the phrase returns `"guide"`, the same owner
and an occurrence identifier in the returned bounds. Inspect
`label:measurement()` for lines, fragments, selected candidate and overflow.
The [typography chapter](engineering/goal/typography.md) covers inline
components, custom annotations, fitting and authoring your own visual.

## Move a retained component

```lua
local F = require("forma")
local ui = F.new()
local Slide = F.transition { duration = 0.2 }
local Tile = F.layer:extend { transitions = { offset_x = Slide } }
local item = Tile { body = F.bake(F.meter {}) }
local list = ui:mount(F.column { F.key("first", item), F.key("second", item) })

list:item("first"):set("offset_x", 40)
function love.update(dt) ui:advance(dt) end
function love.draw() ui:draw() end
```

Calling `list:reconcile { "second", "first" }` keeps both visits and their
current transitions. See [state and transitions](engineering/goal/transitions.md)
for sampling, picking, interruption, removal and user-authored definitions.

## Choreograph an entrance

```lua
local player = F.player(ui)
local tile = list:item("first")
local Arrive = F.tween {
    property = "offset_y", from = 12, to = 0,
    duration = 0.24, marks = { landed = 0.20 },
}
local Pop = F.clip {
    duration = 0.16,
    sample = function(t) return { scale = 1 + 0.12 * math.sin(math.pi * t) } end,
}
local entry = Arrive { target = tile }
local run = player:play(F.parallel {
    entry, F.after(entry:mark("landed"), Pop { target = tile }),
}, { owner = list })

function love.update(dt)
    player:advance(dt)
    for _, cue in ipairs(player:drain()) do print(cue.name, cue.time) end
end

function love.draw()
    local receipt = player:draw()
    if receipt then player:acknowledge(receipt) end
end
```

This extends the keyed list above. Replace its two callbacks with these.
The player advances ordinary transitions too. See [playback](engineering/goal/playback.md)
for clocks, sprite sheets, waits and departures.

## Filter a retained group

```lua
local F = require("forma")
local ui = F.new()
local panel = ui:mount(F.layer {
    body = F.column { F.meter {}, F.meter { value = 0.5 } },
    material = F.material {},
})
ui:draw()
panel:set("opacity", 0.5)
ui:draw()
assert(panel:explain_surface().captures == 1)
ui:unmount()
```

Run this in a LÖVE drawing context. The first draw captures the panel.
The second applies opacity to that source. A custom Shader or author-written
surface callback can use the same boundary.

## Find a runtime behavior

Start at [the mounted UI](forma/runtime/ui.lua) for calls on a screen or [the instance handle](forma/runtime/mounting/instance.lua) for calls on one visit.

| Behavior | Implementation |
| --- | --- |
| Mount, reconcile or retire a visit | [Tree](forma/runtime/mounting/tree.lua), [keyed membership](forma/runtime/mounting/membership.lua) and [resource subscriptions](forma/runtime/mounting/resource_subscriptions.lua) |
| Change a property or inherited package value | [Live values](forma/runtime/properties/values.lua) and [package scope](forma/runtime/properties/package_scope.lua) |
| Animate a change or reserve properties for playback | [Motion](forma/runtime/presentation/motion.lua) and [presentation leases](forma/runtime/presentation/lease.lua) |
| Find a hit or claim an input stream | [Regions](forma/runtime/interaction/regions.lua) and [focus and capture](forma/runtime/interaction/ownership.lua) |
| Draw a visual or reuse pixels | [Paint](forma/runtime/rendering/paint.lua) isolates each visual in a [graphics scope](forma/runtime/rendering/graphics_scope.lua). [Layers](forma/runtime/rendering/layers.lua) track which cached pixels need [rebaking](forma/runtime/rendering/bake.lua). |
| Explain an invalidation | [Diagnostics](forma/runtime/diagnostics.lua) records a bounded history when tracing is enabled. |

## Engineering guides and historical audits

- [Milestone 1 · Build a Forma component in Forma](engineering/goal/first-milestone.md)
- [Milestone 2 · Build layouts in Forma](engineering/goal/structural-layout.md)
- [Milestone 3 · Measured content and typography](engineering/goal/typography.md)
- [Milestone 4A · Visit continuity and transitions](engineering/goal/transitions.md)
- [Milestone 4B · Animation and choreography](engineering/goal/playback.md)
- [Playback measurements and next cases](engineering/audit/playback.md)
- [Transition measurements and next cases](engineering/audit/transitions.md)
- [Typography measurements and Quali migration audit](engineering/audit/typography.md)
- [Layout performance probes and acceptance cases](engineering/audit/layout-work.md)
- [Milestone 4C · Retained surfaces](engineering/goal/compositing.md) and [asset management](engineering/goal/assets.md)
- [4C verification and migration notes](engineering/audit/surfaces.md)
- [Scoped prefab packages](engineering/goal/packages.md) and the [interaction](engineering/goal/interaction.md) proposal
- [Quali menu, input and resource experiments](engineering/audit/conveniences.md)
- [Current goal and implementation order](engineering/goal/README.md)
- [Forma Engine Design](engineering/goal/engine-design.md)
- [Authoring a reusable component](engineering/goal/authoring.md)
- [Standard library and prefabs](engineering/goal/ui-library.md)
- [Composition tests](engineering/audit/design-tests.md) and [implementation evidence](engineering/progress.md)

## Build Forma in Forma

The first standard component wraps a LÖVE drawing function in a visual and
exposes it as the meter's replaceable bar. An application can change its
dimensions, supply a new visual or promote one use into a reusable definition.

```lua
local F = require("forma")
local Compact = F.meter:extend { width = 80, height = 6 }
local Segmented = Compact:extend { parts = { bar = F.replace(Ticks) } }
local progress = Segmented { value = 0.5 }
```

The [meter example](engineering/goal/first-milestone.md) defines the Ticks visual.
Compare the [standard component](forma/standard/components/meter.lua) with the independently
authored [application meter and ticks](tests/support/applications/meter.lua).

## Further design proposal · Reuse a composition

Suppose a gallery shows a portrait beside a name. A second screen needs the same
item with a smaller portrait, a different caption and a trailing control. What
should the second author have to write?

```lua
local CompactEntry = Entry:extend {
    parts = {
        portrait = { size = 32 },
        caption = { style = Muted },
    },
}

local item = CompactEntry {
    subject = artist,
    trailing = FavoriteButton { on_activate = F.intent("favorite", artist.id) },
}
```

The author chooses what changes. The inherited layout should measure the replacement,
the control should receive input inside the row, and both should remain inspectable.
The original gallery should keep its appearance and its own interaction state.
The [worked example](engineering/goal/authoring.md) follows this declaration through those obligations.

Forma targets LÖVE directly. The library should be useful in an editor, a game or a
standalone tool. Its runtime has no dependency on the other libraries.
