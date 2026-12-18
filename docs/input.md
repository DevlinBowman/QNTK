# Bind an intent once

[Identity guarantees](identity.md) · [Quickstart](quickstart.md) · [Chess controls](../examples/chess/README.md)

The standard LÖVE adapter routes physical input through [one profile](../qntk/input/profile.lua), Forma action regions and [one gesture handler](../qntk/input/gesture.lua). Navigation, inspection and gameplay remain separate. A device may point at a piece that cannot move.

| Intent | Keyboard | Gamepad | Pointer |
| --- | --- | --- | --- |
| Navigate | Arrows, Tab, Shift+Tab | D-pad or left stick | Move or touch |
| Accept | Enter, keypad Enter, Space | A or X | Left click or tap |
| Carry a selection | Hold Space and use arrows | Hold X and navigate | Drag with mouse or touch |
| Cancel | Escape | B | Right click |

The first directional input establishes focus at the game's home region when nothing is focused. Pressing accept there can also start a selection. A gold outline shows navigation focus. The same control that began a held action must release it. Movement repeats after a delay. Button activation never repeats.

## Customize mappings

Supply `input` beside `game` and `screen` in `qntk.run`. Each binding list replaces that intent's defaults for the specified device. An empty list removes the mapping. Conflicting explicit bindings are rejected.

```lua
input = {
    bindings = {
        inspect = { keyboard={"i"}, gamepad={"y"}, mouse={3} },
        accept = { keyboard={"return","space"} },
    },
    stick = "left", threshold = .55, release = .32,
    delay = .35, interval = .105, hold = .35, drag = 8,
}
```

A, B and D-pad inherit the intents of Enter, Escape and the arrow keys through Forma's standard translation unless explicitly bound. For example, binding Enter to `inspect` also makes A inspect. X is an additional QNTK accept binding. Custom intents arrive as the second argument to `input:activate(key, intent)`. The game decides what those names mean.

Stick thresholds are normalized magnitudes. Choose `left` or `right`. The lower release threshold prevents chatter. Delay, repeat interval and hold duration use seconds. Drag distance uses logical layout units. A gamepad becomes available on its first input. Disconnecting the active device clears its capture and repeat state.

## Describe the screen's behavior

Each Forma action region publishes one stable key. Use the same key whether reached by pointer or navigation. Supply an `input` object in the layout produced by the screen factory.

| Method | Responsibility |
| --- | --- |
| `:point(key)` | Inspect or preview. A nil key clears the pointer. |
| `:activate(key, intent)` | Handle a completed activation or accepted drop. |
| `:grab(key, intent)` | Optionally select the source when hold time or drag distance is reached. Return true to carry it. |
| `:canDrop(key, intent)` | Admit a destination for that selection. Returning false cancels the drag. |
| `:rejectedDrop(source, pose)` | Optional feedback after clearing a refused pointer drop or a drop outside targets. The final pose is available when a drag recipe presented one. |
| `:clear()` | Clear ephemeral interaction state. Required with `grab` and `canDrop`. |
| `:home()` | Optional preferred initial focus key. |
| `:enabled(key)` | Optional eligibility filter shared across devices. |
| `:scope()` | Optional stable table of permitted keys mapped to true while a modal owns input. Return nil on dismissal. Reuse the same table until the scope changes. |
| `:sync()` | Rebuild game-specific display information on a new decision. |

The adapter carries the current scoped controls as `layout.match`. For direct `qntk.screen(layout, profile)` calls, supply that field yourself. A decision or modal change retires captured input and requires a new presentation before more actions. The immediate `screen:press(x,y)` convenience sends a complete click. LÖVE dispatches real presses and releases separately.

For pointer feedback, attach a [Forma drag recipe](../forma/docs/using-components.md#attaching-drag-behavior)
to the source. QNTK admits that presentation after `input:grab` succeeds for
a mouse or touch gesture. A [chess pickup](../examples/chess/ui/pickup.lua)
uses the resulting pose for rendering. The original pointer coordinates
still determine preview and drop eligibility.

A layout can supply `playback(root, player, viewport)` to bind one-shot effects
to the mounted screen. `viewport()` returns the same left, top and scale used
for input and drawing. The screen advances the player once per update. Return
an optional function to inspect completed runs after each advance. A cancelled
grab, a source release and an accepted drop bypass rejection feedback.

## Select a published action

```lua
local move = qntk.selection(controls, {
    source = "from",
    target = "to",
    choice = "promotion",
})
```

The field names refer to public `row.data`. An optional `include(data)` selects a subset of routes. Source, target and choice IDs may be numbers or strings. A target with one route submits directly. Distinct alternatives remain in `move.choices` until chosen. A repeated tuple is an error. Use separate namespaces for presentation keys when different kinds of object can share a numeric ID.

- `move:count(id)` gives the number of routes for a source.
- `move:activate(id)` selects, reselects, opens alternatives or submits the current row.
- `move:point(id)` returns a preview containing the original row and projected view when available.
- `move:grab(id)` and `move:canDrop(id)` reuse the same selection for a held action.
- `move:clear()` cancels, and `move:sync()` refreshes the index when the decision changes.

See [chess input](../examples/chess/ui/input.lua) for the complete binding. A direct, ranged or multi-stage prompt may need its own interaction. The selection helper handles flat published routes.
