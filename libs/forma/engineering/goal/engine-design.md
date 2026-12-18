# Forma Engine Design

[Current goal](README.md) · [Authoring examples](authoring.md) · [Composition tests](../audit/design-tests.md)

**Draft for discussion · 16 December 2026.** The guarantees below describe the
proposed design. The names and shape of Lua declarations are provisional.

## I. Authoring an interface

An author should be able to define the vocabulary of an application and then use
that vocabulary to compose its screens. A user-defined portrait, layout or gesture
should participate in the same mechanisms as a built-in one.

Take three ideas from HTML and CSS. Structure names the things in the interface.
Styles designate how they appear under different conditions. Layout establishes
relationships that survive changes in size and content. Use ordinary Lua to author
all three. Let a component expose exactly which parts, values and insertion points
other authors may customize.

### Build Forma in Forma

Publish standard components through the public [authoring API](authoring.md).
An application must be able to recreate, specialize and inspect them using the
same constructors. Keep engine primitives limited to capabilities a composition
cannot supply. If a bundled component needs privileged access, first identify
the public guarantee missing from its building blocks. The [meter](first-milestone.md)
is the first test of this rule.

### Keep LÖVE in charge

LÖVE supplies the window, graphics, fonts, input devices, audio and frame loop.
Use native resources directly. Ask a Font for its metrics, then apply wrapping
and placement policy. Use the host's Image, Quad and Shader for a fitted image.
Let a custom visual call ordinary LÖVE drawing functions in its local bounds.
Borrowed resources retain their owner. Unmounting a component must leave them usable.

The host creates a UI with `F.new()`, mounts a declaration with `ui:mount(root)`
and decides which events, updates and draws to forward. Forma installs no global
callbacks. Layout alone should be usable with an application's own drawing,
and a mounted overlay should coexist with a game drawn directly in LÖVE.

| Owner | Decisions |
| --- | --- |
| Foundation | Identity, lifetime, property resolution, relationships, geometry, input and time |
| Standard library | Consequences of choosing a mechanism such as scrolling or selection |
| Prefab | A working composition with explicit, replaceable conventions |
| Application design system | Vocabulary, visual language, roles, styles and interaction policies |
| Screen | Which objects appear, what they represent and which intents they expose |
| Application or host | Meaning of an intent, authoritative data, permissions and effects |

These are responsibilities. A separate subsystem for each row would need independent justification.

## II. Candidate fundamentals

For each candidate, ask what distinction would be lost if it were removed. A
standard composition can have a first-class API even when existing operations
implement it completely.

| Concept | Distinction to preserve | Consequence |
| --- | --- | --- |
| Object | Definition, declaration, mounted instance and visit | Reusing a template shares no mutable instance state |
| Property | Declared, resolved and currently presented value | A transition can be interrupted at the value on screen |
| Relationship | Containment, representation and association | Two portraits can refer to one subject in different panels |
| Geometry | Measured size, arranged bounds, visual pose and interaction shape | A moving face can keep a stable hit area |
| Appearance | Shape, material and drawing order | A custom shader can reuse placement and clipping |
| State | Local value, derived value and external observation | Changing a selection can update an inspector without copying the subject |
| Input | Physical observation, hit candidate and captured stream | A drag can continue outside the original bounds |
| Behavior | Recognition, arbitration and resulting intent | A drag can cancel activation without disabling hover |
| Time | Clock, interval, interruption and completion | Battle motion can pause while menus continue |

Composition and inspection apply to every row. Keep the list open to revision.
For example, investigate whether time needs any special machinery beyond clocks,
scheduled changes and lifetime. An animation name alone gives no reason to add one.

## III. Ownership throughout a visit

### Identity and relationships

A definition may be used many times. Within a collection, the owning instance and
a stable item key identify a placement across reorder. Repeated appearances of one
subject require distinct placement keys. Reject duplicate sibling keys. Labels,
array positions and serialized hierarchy paths are unsuitable as subject identity.

A visit begins when a placement mounts and ends when it retires. Reordering a
retained placement preserves its visit. Removing it and later mounting the same
key starts another visit. Old captures, timers and completion callbacks remain
bound to the old visit. A departing visual may finish drawing from retained,
authorized data after its live interaction rights end.

Containment supplies layout and style scope. Representation links an appearance
to an opaque subject. Other associations can express a preview trigger, an anchor
or a related highlight. Make relationships queryable in both directions within
their declared scope. Sharing a subject alone grants no additional interaction.

### State and properties

The owner of a value publishes changes. Local state belongs to a particular
instance or an explicit shared owner. A derived value reads its inputs without
writing them. External records enter through the application boundary. A binding
to a record gives the UI a way to observe it.

A property declaration describes admissible values, its default, inheritance,
combination and optional interpolation. Derive invalidation from the consumers
of each value. Keep a trace of the winning designation and the inputs that
gave it effect. Reject incompatible values and
dependency cycles with the relevant declaration paths. Detect a static conflict
when composing a definition and a data-dependent conflict when its inputs arrive.

### Geometry and presentation

Measurement answers how much space an object wants under given constraints.
Arrangement assigns bounds. Projection maps local coordinates to a containing
space. Clipping limits the result. Depth orders groups and their parts.

Derive paint, picking, navigation and inspection from that resolved arrangement.
Declare which pose supplies interaction geometry. A menu button can move on
hover inside a fixed target. A moving Card can instead follow its displayed pose.
A gap may preserve a preview while accepting no click. These are separate decisions
even when they use the same rectangle.

A custom layout receives constraints and measured children and returns placements.
A custom visual receives its resolved bounds, coordinate system and clip. Forma
restores LÖVE graphics state after the draw. A visual needing precise picking
can provide a local shape. Arbitrary drawing commands do not reveal a hit shape.

### Measured content

[Typography](typography.md) exercises the same measurement result through
layout, rendering, hit testing and inspection. One authored span may have
several visible fragments. Preserve the occurrence within its source and
visit. An application supplies the association and resolves current behavior.
Shared preparation may retain immutable layout and native resource references.
Mounted state, mutable actions and host graphics state stay outside it.

## IV. Changes over time

### A frame and an input

The application owns the LÖVE callbacks. It supplies events, elapsed time, viewport
changes and detached records. Forma resolves affected dependencies and presents
the result through LÖVE. Drawing alone must never advance application state or
emit an activation. Multiple draws of an unchanged frame have the same meaning.

For a pointer interaction, distinguish three questions.

1. **What did the player point at?** Pick against the displayed geometry, clips
   and ordering. Preserve the identity of the presented subject.
2. **Which behavior owns the interaction?** Resolve candidates under the current
   scope, capture and competition policy. Record why alternatives lost.
3. **What can be done now?** Check the current visit and applicable intent binding.
   The application checks the latest authorized offer before requesting an effect.
   The host remains responsible for accepting it.

If a target disappears, never silently substitute its neighbor, a reused key or
the new object at the same coordinates. A retained visual may still support
explicit historical inspection. It cannot inherit current authority by proximity.

### Gestures, focus and motion

A recognizer states its required inputs, claim conditions, compatibility with
other recognizers and terminal outcomes. A pending press may become a click,
a scroll or a drag. The chosen policy settles competing claims. A capture has
one owner per claimed stream and a single terminal result. Define cancellation
on removal, lost focus or scope changes. Report unresolved ambiguity.

Focus belongs to a scope. Preserve the focused key across reflow and derive
navigation from the resolved layout or explicit links. If the focused visit ends,
use a declared fallback within the active scope.

A transition names the property, clock, duration and interruption policy.
Retarget continuous motion from its presented value. Keep intent delivery
independent of frame rate. A presentation delay can defer an explicit intent
only under application policy. Completion never creates gameplay permission.

## V. Compatibility and inspection

A compatible extension must preserve the guarantees of every mechanism it keeps.
A rotated child remains pickable under its parent clip. A custom entry works in
a virtual collection. A replacement that drops a required capability should fail
with the part, consumer and missing capability identified.

The same public definitions should support authoring, live use, observation,
intervention and explanation. For each resolved answer, an inspector should
be able to identify its owner, scope, relevant time and reason. Explain rejected
operations as well as successful ones. Inspection is read-only. Expose only
information available to the inspecting client.

Keep enough evidence to explain an active gesture or retained departure.
Specify bounds before adding history beyond those lifetimes. Measure repeated
queries, invalidation and retained memory separately. Storage strategy, caching
and a possible native implementation remain engineering choices.

## VI. Open design questions

- Which property expressions need explicit dependencies, and which can be tracked
  reliably through ordinary Lua reads?
- How far can directed measurement and arrangement go before a constraint solver
  earns a place? Start with a concrete failing layout.
- What happens to focus, capture and local state when a virtual item leaves the
  visible window but remains in the collection?
- Which lifecycle guarantees can a custom draw or layout callback support, and
  what extra data must it supply for accurate inspection?
- How much evidence should survive a completed interaction, at what cost and
  under whose retention policy?

Use the [composition tests](../audit/design-tests.md) to settle these questions.
Record observations separately from decisions.
