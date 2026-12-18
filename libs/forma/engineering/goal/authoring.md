# Authoring in Forma

[Engine design](engine-design.md) · [First implementation milestone](first-milestone.md) · [UI library](ui-library.md)

**Design direction · 16 December 2026.** The gallery examples specify proposed
behavior. See [the meter](first-milestone.md), [layouts](structural-layout.md)
and [typography](typography.md) for the implemented subset.

## One public vocabulary

A LÖVE developer can wrap an existing draw function with `F.visual`, compose it
using `F.component` and publish the result as an ordinary Lua module. A definition
from `require("components.portrait")` should work everywhere a compatible bundled
definition works. Standard components use the same public constructors.

| Stage | Example | Owner |
| --- | --- | --- |
| Definition | `local Heading = F.text:extend { font = heading_font }` | Reusable defaults, accepted inputs, public parts and behavior |
| Declaration | `local title = Heading { text = "Inventory" }` | One reusable description with supplied values and bindings |
| Instance | `local live = ui:mount(title)` | One visit with resolved geometry, mutable local state and active interactions |

Calling a definition creates a declaration. Mounting the same declaration twice
creates independent instances. Definitions and declarations are immutable. This
applies to Forma's description of a resource. A supplied LÖVE Font, Image, Quad,
Canvas or Shader retains its native identity and its owner's lifetime.

Use `:extend` on a definition or declaration to produce another definition.
`title:extend { text = "" }` promotes the one-off title to a reusable template
that keeps its font. Promotion captures supplied values and bindings, never a
mounted object's current hover, timers or local edits. An explicitly shared
state source stays shared.

## Properties and bindings

```lua
local F = require("forma")
local P = F.props

local Size = F.number { default = 64, min = 1 }

local Portrait = F.component {
    properties = {
        size = Size,
        image = F.required(F.image_source),
        rounded = false,
    },
    body = F.image {
        source = P.image,
        width = P.size,
        height = P.size,
        radius = F.choose(P.rounded, P.size / 2, 0),
        fit = "cover",
    },
}
```

A scalar default declares a property of that type. Use an explicit descriptor
for bounds, required inputs, optional values or a reusable contract. `F.property`
can additionally describe inheritance, combination and interpolation. A shared
descriptor shares rules. Every instance has its own resolved values.

`F.props` references the component whose body contains the expression. Here
`P.size` belongs to Portrait even though the receiving object is an image.
A slot default authored in an extension reads the extended component's properties.
A caller's slot content retains its declaring scope. A reference passed through
a part must retain its origin on specialization. Reject an unresolved reference
with the property and enclosing definition named.

Use arithmetic for simple references, `F.choose` for a deferred branch and
`F.compute(function(p) ... end)` for ordinary Lua conditions and calculations
over resolved inputs. Computations must be read-only. Reject dependency cycles
with the path of reads. `F.state(initial)` denotes an explicit mutable source.
A local instance edit changes only an unbound writable input. Change a binding
through its owner.

The consumer determines the work affected by a change. A size feeding both
measurement and a corner radius affects both layout and paint. A color consumed
only by paint leaves measurement valid. An opaque callback needs declared inputs
or conservative reevaluation until the runtime can establish its dependencies.

## Compose an entry

A gallery entry places a portrait beside a caption. A second screen wants a
smaller portrait, a muted caption and a trailing control.

```lua
local Entry = F.component {
    properties = { subject = F.required(F.reference) },
    body = F.row {
        gap = 8,
        padding = 8,
        align = "center",

        F.part("portrait", Portrait { image = P.subject.image }),
        F.part("caption", F.text { text = P.subject.name, width = F.fill }),
        F.slot("trailing", { optional = true }),
    },
}

local Muted = F.style { color = "#A4ADBB" }

local CompactEntry = Entry:extend {
    parts = {
        portrait = { size = 32 },
        caption = { style = Muted },
    },
}

local FavoriteButton = F.button:extend { text = "Favorite" }

local item = CompactEntry {
    subject = artist,
    trailing = FavoriteButton {
        on_activate = F.intent("favorite", artist.id),
    },
}
```

Named fields supply values. Positional entries define ordered children. For
programmatically generated children, `children = items` produces the same order.
Reject mixed forms and sparse sequences. Derive the part index from the body.
Each public part has one name and one position. Private children need no names.

A **part** exposes a constituent for customization. A **slot** accepts content
at a designated position. A component may designate one default slot for
positional content. An empty optional slot consumes no space or gap. Reject
duplicate part names, ambiguous slot and property names, and supplying a slot
both by name and position.

## Specialize without copying

A use site and `:extend` accept the same compatible overrides. One creates a
declaration, the other publishes new defaults. Apply operations by their meaning.

| Operation | Result |
| --- | --- |
| Omission, including Lua `nil` | Keep the inherited designation |
| Assignment, including `false` or `0` | Set that field after contract checks |
| `parts = { portrait = { size = 32 } }` | Patch the exposed fields of the named part, preserving its image binding |
| `F.replace(OtherPortrait)` | Substitute the part and carry forward its explicit inputs and bindings. The replacement supplies its own defaults. |
| `F.remove` | Remove an optional constituent and its placement if no remaining consumer requires it |
| `F.reset` | Return a property to its declared default, clearing inherited overrides |
| Ordered list | Replace the whole list. Never merge children by index. |
| `F.append { ... }` | Append to an ordered composition |
| `insert = { F.before("caption", badge), F.after("caption", count) }` | Insert relative to named parts in declared operation order |

A variant is a named specialization published by the component author. Preserve
the base and siblings. A replacement must satisfy retained inputs, events,
measurement and other required capabilities. Report missing requirements at
composition time when knowable. Defer data-dependent checks until values arrive.
A failed edit leaves the last valid instance intact.

## Compose style and behavior independently

```lua
local Surface = F.style {
    background = "#242831",
    hover = { background = "#394250" },
    transition = { background = 0.12 },
}

local Selectable = F.behavior {
    uses = { F.hover {}, F.focus {}, F.press {} },
    emits = { "select" },
    on_activate = function(context)
        context:emit("select", context.subject)
    end,
}

local GalleryEntry = CompactEntry:extend {
    style = Surface,
    behaviors = F.append { Selectable },
    trailing = FavoriteButton { on_activate = F.intent("favorite", P.subject.id) },
}
```

An entry can change appearance while keeping its gestures. A behavior declares
what it requires, consumes and emits. Its state belongs to one mounted use.
A trailing control that claims activation must not also select its enclosing
row. The host handles `favorite`. An intent alone does not mutate the subject.

Resolve replaceable properties from default and permitted inheritance through
base, derived and instance designations. Within each level, apply the style
or ordered `styles` list, then explicit fields. Preserve unrelated fields of
a conditional style. Conflicting conditions require declared precedence or a
combiner. Lua table traversal order must never choose a winner. Conditions may
use container size so a sidebar can remain compact inside a wide window.

## Inspect the result

Before mounting, `Entry:describe()` exposes accepted properties, defaults, public
parts, slots, events, behavior requirements and available variants. Use the same
descriptors for documentation, validation and editing tools. Keep private
implementation details private.

On an instance, `live:part("portrait"):property("size")` returns the resolved
size. `:bounds()` reports geometry. `:explain("size")` follows the winning value
to its source and dependencies. Distinguish the requested, resolved and currently
presented values when constraints or transitions intervene. Inspection has no
side effects.

The [meter](first-milestone.md) proves the underlying definition model. The
[layout proposal](structural-layout.md) extends it to ordered children before
the [gallery acceptance case](../audit/design-tests.md#1-specialize-an-entry)
exercises the complete composition.
