# Complete interface concepts

[Current goal](README.md) · [Engine design](engine-design.md) · [Composition tests](../audit/design-tests.md)

**Proposed scope.** Once an author names a concept, what work should Forma
perform on their behalf? What decisions distinguish one application from another?

The [Quali probes](../audit/conveniences.md) exercise shared menu sizing,
pointer gaps, popup hit routing and borrowed sprites. See the proposed
[package rules](packages.md), [interaction contracts](interaction.md) and
[asset ownership](assets.md) for the next public authoring cases.

## A standard component is an application of the public API

Start with the [meter](first-milestone.md). Once input and layout exist,
write a button the same way. This proposed definition exposes its label and
accepts optional leading content. An application can replace the label or
place an existing LÖVE image beside it without rebuilding activation.

```lua
local F = require("forma")
local P = F.props

local Button = F.component {
    properties = { text = "", disabled = false },
    events = { "activate" },
    behaviors = { F.hover {}, F.focus {}, F.press {} },
    body = F.row {
        gap = 8,
        align = "center",
        F.slot("leading", { optional = true }),
        F.part("label", F.text { text = P.text }),
    },
}

local Confirm = Button:extend {
    parts = { label = { font = heading_font } },
}

local accept = Confirm {
    text = "Apply",
    leading = F.image { source = check_image },
    on_activate = apply_changes,
}
```

The host supplies the Font, Image and handler. The press behavior emits the
component's activation event and observes its disabled property. Focus and
pointer input share that operation. A replacement label must still accept
the retained text binding. Test a locally defined Button and the bundled one
with the same activation, focus, clipping and disabled-state cases.

## Mechanisms and author choices

| Declaration | Obligations that follow | Choices left to the author |
| --- | --- | --- |
| Measured text | Use consistent font metrics for wrapping, baseline, layout and painting. Report overflow. | Typeface, reading size, overflow policy and content |
| Row, grid or custom layout | Measure, arrange and expose child geometry under constraints. Preserve clips and transforms. | Ordering, sizing, spacing, projection and depth |
| Keyed collection | Preserve correspondence across reorder, expose membership and distinguish removal from clipping. | Keys, filtering, sort order and item design |
| Scrollable viewport | Maintain extent, bounds, offsets, clipping, reveal and synchronized indicators. | Axis, overscroll, chaining and focus policy |
| Selection | Retain exact keys, enforce the chosen cardinality and distinguish draft from confirmation. | Replacement, toggling, deselection and confirmation rules |
| Activation | Coordinate enabled state, gesture recognition, device bindings and one semantic result. | What activation means and which bindings apply |
| Drag and drop | Track origin, threshold, capture, current candidates, release and cancellation. | Payload, target compatibility, visual feedback and effect |
| Focus scope | Retain a valid focus, navigate, transfer and restore it on scope changes. | Traversal order, initial focus and fallback |
| Overlay | Anchor, constrain, order and expose dismissal and input scope. | Whether it blocks, follows a subject or survives departure |
| Transition | Sample a clock, interpolate, interrupt and retire the appropriate visit. | Duration, curve, clock, hit pose and retention |
| Related emphasis | Resolve links, propagate a treatment within scope and remove it when its cause ends. | Relationship, visual treatment and whether a hint opens |

These are candidates for common contracts. Implement the smallest useful
composition first. A collection should work without selection. A custom layout
should work without scrolling. A hover relationship should work without a popup.

## When a prefab earns its place

A prefab packages a usable arrangement of existing definitions. Its public
description lists the conventions chosen and the parts, slots, values and
behaviors that can be replaced. Inspection follows the same definitions used
by a hand-built composition. Avoid private selection stores, extra pointer
routers or a second animation clock hidden inside a prefab.

The [gallery entry](authoring.md#compose-an-entry) can participate in a larger
composition without acquiring knowledge of the collection or its host.

```lua
local artists = F.source()
local selected = F.state(nil)
local gallery = F.collection {
    source = artists,
    key = "id",
    item = GalleryEntry,
    layout = F.grid { min_width = 180, gap = 8 },
    selection = F.single { value = selected },
    scroll = "vertical",
}

local ui = F.new()
artists:publish(gallery_records)
ui:mount(gallery)
ui:on("favorite", toggle_favorite)
```

The host supplies records and forwards its chosen LÖVE events to the mounted UI.
Each item receives its record as the subject. The selection mechanism consumes
the item's select event and retains its key across reorder. A trailing Favorite
activation belongs to that control. GalleryEntry supplies its own subject's ID
to the trailing button through the slot binding.

For a **browser**, start with a keyed collection, scrollable viewport and
optional selection. A prefab can supply a search field and side inspector.
Replace the field with a palette filter, move the inspector below the grid
and disable selection. Retain navigation, clipping, measurement and inspection
where their requirements still hold.

For a **window**, let a title bar, body and actions occupy named slots. A
prefab may choose initial focus, dismissal and a modal scope. Moving actions
to a sidebar should preserve their intents. A blocking confirmation and a
nonblocking tool palette require different input policies.

## Evidence from Quali

Use the original UI as a source of behavioral examples. Keep Quali vocabulary
and its specific decisions in the application.

- Card collection surfaces (`quali/ui/love/cards/collections/README.md`)
  distinguish placement, visible geometry and virtual navigation from Deck actions.
- Card transfers (`quali/ui/love/cards/README.md#card-transfer-interactions`)
  separate the lifecycle of a drag from what Tune and Brew do with the drop.
- Contextual hover (`quali/ui/love/STYLE_GUIDE.md#contextual-hover-for-button-groups`)
  preserves a preview across a small gap while keeping activation inside the button.
- Battle input (`quali/docs/intent/client-boundary.md#battle-unit-input-conveniences`)
  distinguishes a represented unit, the floor beneath it and a pending decision.

The strongest evidence for reuse is a second application changing one convention
without reimplementing the other obligations. Record what the caller still has
to know about the mechanism's internals.
