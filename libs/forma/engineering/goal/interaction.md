# Reusable interaction and feedback

[Scoped packages](packages.md) · [Playback](playback.md) · [Quali evidence](../audit/conveniences.md)

## Whole-button targets

[Buttons](../../forma/standard/components/button.lua) and [pointer routing](../../forma/standard/input/pointer/hover.lua)
are available now. A button publishes its entire arranged rectangle as
an action. Its content can be empty or a single child of any kind.
A custom measure, arrange or draw hook can change the presentation without
having to calculate a hit box.

```lua
local Button = F.button { draw = paint_row }
local Picker = Button:extend { select_on_hover = true, height = 36 }
local row = Picker { id = "audio", width = 420, Label { text = "Audio" } }
local ui = F.new()
local root = ui:mount(row)
local pointer = F.pointer(ui)

-- After each successful draw, unchanged geometry takes a revision check.
ui:draw()
pointer:refresh()

-- Supply coordinates relative to the mounted root.
local function route(x, y, pressed)
    local choice, direct, owner = pointer:button(x, y, pressed)
    if choice then select_category(choice) end
    return direct, owner
end
```

The pointer sets `hovered` on at most one live button. A picker requests
selection on entry. An ordinary button requests activation only on press.
The application owns the selected ID and updates `selected` on its previous
and current rows. It can preserve selection across a gap or into a detail
pane. An empty ID or disabled button publishes no target. A hover repaint
cannot swallow the next press. Retired owners and IDs that changed since
the last draw cannot activate their old actions.

Use `pointer:button` on a channel of buttons. For mixed regions,
`pointer:pick(x, y)` returns a key and owner without changing any properties.
Clear transient hover with `pointer:hover(nil)` on focus loss. The host
owns drag capture and coordinates outside the root. See the [public tests](../../tests/features/components/buttons.lua)
and Rice family (`quali-on-forma/app/desktop/style.lua`).
[Drag attachments](../../docs/using-components.md#attaching-drag-behavior)
are available through `F.drag` and `F.draggable`. The broader feedback and
competition APIs below remain proposals.

## One pointer can have several answers

| Question | Example answer while crossing a gap |
| --- | --- |
| Which control is actually under the pointer? | None |
| Which preview is still useful? | The last enabled row in this connected group |
| Who owns a held pointer stream? | The source of the captured drag |
| What accepts a drop? | An eligible destination under the current point, if any |
| What has focus or remains selected? | The previously focused or committed choice |
| What can the host perform? | Only a currently authorized intent |

Use one published geometry revision for each decision. Apply clipping,
ordering, enabled state and the declared hit pose. A button face can slide
on an `F.layer { hit = "layout" }`. A moving Card may use its presented
pose. A visual hover treatment must never move the target out from beneath
the pointer unless explicitly requested.

## Define the feel once

The following is proposed package code. A Button already owning press and
focus would add only the feedback recipe. Ordinary callers use Menu.Button.

```lua
local MenuPreview = F.contextual_hover {
    gap = controls.standard.context_gap,
    entry = "preceding",
    retain = "connected",
}
local MenuFeedback = F.behavior {
    uses = {
        F.hover { hit = "layout" },
        F.cues { enter = navigation.cues.hover, activate = navigation.cues.activate },
        F.lift { x = -navigation.hover_shift, transition = Slide },
    },
}
local Transfer = F.behavior {
    uses = {
        F.press { activate = "release_inside" },
        F.drag { threshold = 8, anchor = "grab", capture = "on_claim" },
    },
    emits = { "activate", "drag_start", "drop", "cancel" },
}
```

Install MenuPreview once on the container of compatible buttons. Use a shared
profile for timing, thresholds, hover shift, selected versus hovered treatment,
sound, repeat and reduced motion. A view can reskin the button, replace lift
with tint or disable sound without changing gesture recognition. Reuse 4A
transitions and 4B clips. Deliver cue requests to the host once per actual
state edge. No playback, intent or audio dispatch during draw.

### Contextual hover

1. Resolve the topmost actual hit. An enabled face takes context immediately.
   A disabled face cannot inherit activation from a neighbor.
2. Use final visible rectangles within the declared group. Bridge short
   horizontal or vertical gaps and enclosed grid intersections. Respect
   disabled separators, clips, wide section breaks and unrelated groups.
3. In a valid gap, retain the previous eligible member of the connected
   group. Cold entry chooses above or left, then upper left at a grid
   crossing. Quali chooses the shorter axis gap and prefers vertical on ties.
   Leaving the group restores the fallback. Never invent a hit in a gap.
4. Rebuild adjacency on relevant geometry, eligibility or membership changes.
   Reuse it for pointer motion. An entrance may resolve destination preview
   immediately while the host still blocks activation. Keep pointer hover,
   controller preview, deliberate selection and pressed state independent.

A picker may opt into selecting an actual row on mouse entry so its detail
pane stays interactive after crossing into it. A controller may preview
before confirming. A parked pointer can require fresh motion before exposing
a new hint when another view moves underneath it. Re-evaluate geometry for
safety without synthesizing pointer movement or replaying hover sound.

### Press, drag, scroll and release

One coordinator per input root receives host events. Public recognizers
propose claims on a pointer stream. Resolve children before a containing row
according to declared competition policy. A child command cannot also activate
its parent. Report ambiguous simultaneous winners. A scroller and draggable
item may wait for a directional threshold. Preserve keyboard and controller
access to the same semantic activation.

At press record the exact visit, binding revision, pointer, origin and
normalized grab point. A pending click may become a drag on move **or on
release**. Crossing is sticky. Once claimed, cancel click, retain capture
outside the source and use a separate query for drop candidates. Draw the
ghost relative to its original grab point. Reordering a hand, transferring
a record or aiming an Ability are application policies over that gesture.
Release publishes one result. Removal, disabled input, lost focus, a blocking
scope or an invalid source cancels it. Never redirect to a replacement visit
with the same key. The host resolves current authorization separately.

## Popups are ordinary compositions with explicit routing

```lua
local hint = F.overlay {
    anchor = keyword, body = DefinitionHint { entry = entry },
    input = "pass_through", placement = Beside, dismiss = "source_exit",
}
local chooser = F.overlay {
    anchor = button, body = AbilityStrip { items = choices },
    input = "panel", dismiss = "leave_group",
}
```

| Input policy | Behavior |
| --- | --- |
| Pass through | An inert hint or notification paints above the source. Underlying controls retain normal input. |
| Controls only | A notice action or floating palette claims its controls. Surrounding space remains usable. |
| Panel | The visible panel blocks clicks through its blank interior. Outside follows the declared dismissal and consumption policy. |
| Modal | The active scope blocks the background and manages initial focus, cancellation and restoration. |

Treat dismissal, focus, anchor lifetime and input policy independently.
An outside press can close and consume or close and continue, explicitly.
Prevent accidental dismissal followed by activation underneath. A chooser
can retain its preview over a padded strip and its gaps while only icons
start actions. Quali consumes a press in the strip's gaps and can switch
sources on an outside press. Defer leave dismissal for an active captured drag.

Anchor to an existing visit or a particular retained text fragment. Fit
inside the safe viewport, prefer a side, flip or clamp as space permits,
avoid the source and keep the tail attached. Keep overflow scroll state
for the same identity. Reset it when content changes. A transient hover
may temporarily supersede a pinned fallback. A timed hint needs a single
deadline. A retained visual without authorization cannot open new actions.

## Runtime boundary and acceptance

The Collection trial (`quali-on-forma/engineering/collection.md`)
exposed a difference between a visit and its published action rectangles.
A visit can paint several targets, publish only an inset or omit a disabled
target. The first hover tint invalidates live picking until the next draw.
A press can arrive in that interval.

`ui:regions(channel)` now returns a detached array in hit priority order
after a successful draw. Each entry has `key`, `owner`, `occurrence`, `x`,
`y`, `width` and `height` in root coordinates. The default channel is
`hover`. This uses the same projection, hit mode, visibility holds and
ancestor clips as `ui:hit`. It returns nil while unpublished and an empty
array when the channel is empty. Request it only when a group needs new
geometry. A previously returned array is historical. Check owner lifetime,
discard it on changes to geometry, membership or eligibility and resolve
current intents separately. Keep using `ui:hit` for ordinary point picks.

The library supplies focus, capture, drag recognition and playback.
Recognizer competition and overlay policies remain proposals. The Quali adapter uses its
existing contextual hover policy on these published rectangles.

Run the same cases with a standard control and an author-built one. Test
forward and reverse gap traversal, grid intersections, cold entry, a clipped
neighbor, controller takeover, parked pointers, click versus drag versus
scroll, release-only crossing, resized ghosts and cancellation. Cover all
four overlay policies, a moving baked keyword and a modal opening during a
drag. With 120 idle rows require zero gesture work, adjacency rebuilds,
text preparation and new bakes. One move should change only the affected
faces, preview and requested feedback. Report actual composites separately.
