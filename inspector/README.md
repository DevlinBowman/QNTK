# QNTK Inspector

Use QNTK Inspector to pick a rendered object, follow its rules and history, and tune its motion while the game runs. The companion window works with the game's existing declarations.

## Browse a headless game

Run `qntk browse .` from a game directory. Press **s** for the standard library. Use **→** and **←** to expand and collapse branches such as **Space → Movement → Move**, **/** to search names and descriptions, and **Enter** to inspect a call. Its signature and source come from Strata. Purpose, grouping and authoring guidance come from the [capability guide](../docs/standard-capabilities.md) when available.

Press **d** for game declarations. A recorded **Native** link opens the standard constructor. Follow **Capabilities** to the generated Actions, Queries and facts. Choose a fact and **History** to see retained publications. **Membership** lists current owners with nonempty lists. For a Thing, **Models** and **Instances** separate registered templates from live setup copies. Press **h** to go back and **q** to exit.

## Open the companion window

On macOS, run `qntk dev .` from a game directory with the [linked launcher](../docs/quickstart.md#use-qntk-from-any-game). From the SDK root, try `./bin/qntk dev examples/chess` without installing anything. The normal `run` and `test` commands omit the companion. The development command uses the game's ordinary save identity, so playing a move still has the game's usual effects.

1. Open **Motion → Rejected drop → Square e2**. The editor shows the square, attachment and recipe together. **Browse** returns to the motion list. You can also Option-click e2 or use **F2** or **Pick** and click the square. Escape cancels picking. If a target has several motions, pick its named attachment in the UI tree.
2. Choose **Arm loop**, drag the e2 pawn sideways onto d2 and release it once. The rejected drop repeats. **Disarm** cancels the wait. If the motion already played, choose the ready target and use **Loop replay**. Choose **Stop loop** to stop the preview.
3. Drag **Landing → Height**. Sliders send changes immediately. **Applied** confirms that the game accepted the displayed value. The current pass finishes unchanged and the next pass uses the edit. A typed number remains a draft until you press Return. The edit belongs to the square, so moving the pawn to another square leaves the edit behind.
4. Use **Reset** beside a field or **Reset all** for that attachment. **Save preset** replaces one local development preset for this application. **Load preset** applies its overrides to the selected behavior in one operation. Incompatible fields leave the current recipe intact.
5. Close the inspector independently or press **F1** or **Command-D** in the game to toggle it. Closing stops looping. Edits stay with their mounted visits. Quitting the game closes the child. No listener or background service is needed.

[The launcher](launch/qntk.lua) uses the standard application adapter. The host sends detached views over a bounded, nonblocking local socket inherited by a second LÖVE process. The [Forma panel](window/panel.lua) returns only scoped requests. The session checks the selected visit and selection revision before acting. A preset lives in a Memoria record under the application's LÖVE save directory in `developer/`. Project configuration stays unchanged.

## Inspect Relay

Run `./bin/qntk dev examples/relay` on macOS. In **Strata**, open **Declarations → Action.Reactor → contract → interface** for the authored fields. Follow **usedBy → Concept.Grid → applications → systems.1** for its operands and reads. After a charge, **History** links to the retained Reactor call. **Application** returns to its exact site.

**Definitions → Damage → contract** shows the exported action's admission query and possible public facts. In **Trace**, follow a Bounty occurrence's `cause` input to the individual destruction. **Eligibility** reads the participant's routes, answers, range and published refusals. Opening a previewable row requests its projection from the same controls as play.

**Configuration** uses the game's opted-in constructor description and defaults. Increase the starting energy, then inspect **Opening → view → board** or open a route's projection. Each accepted edit creates a fresh isolated opening with storage disabled. Invalid changes retain the last successful trial. **Reset** restores the declared defaults. This does not edit source files or replace the active checkpoint. [The headless check](tests/relay.lua) exercises navigation, stale clicks, invalid edits and reopening.

## Inspect a running game

Both macOS windows accept the click that activates them. They remain separate LÖVE processes with independent keyboard focus. The first click on a game control can play a move. Use Option-click or arm Pick to inspect it instead.

**Motion** identifies the attachment and its scope. In chess, **Square e2 only** means the rebound belongs to that mounted square for this session. A pawn moving from e2 to e4 leaves the edit on e2. Another piece using e2 can inherit the edited rebound. The original shared motion profile and other squares stay unchanged. Saving a preset makes a local copy for explicit reuse. There is no shared-edit mode yet.

**UI** follows Forma’s mounted tree. Pick a square, use **Up** to reach its board layout and open a sibling square. Named motion rows open the specific attachment. **Select target** remains available on actions without a motion. Neither activates the action in the game. The blue outline identifies the inspected box. Each node reports visible bounds, focus, layout work and available scalar properties. Picking outside an action falls back to the last painted box in the point report.

**Hitboxes** draws mint action regions, including their clipped polygons. **Layout** draws amber visible boxes, including elements that accept no input. Toggle either independently from any tab. Both use the game’s current viewport, including letterboxing.

With **Layout** on, open **Strata → Objects**. Hover **Object #3** to tint a1 mint on the board. Hover e8 on the board and its entry comes into view, even when it is far down the list. Leaving restores your scroll position. The same hover connects UI children, related object links and trace subjects. It never activates a game action, moves keyboard focus or replaces a picked motion. Option-click to keep a selection.

**Runtime** reads the current participant publication. Try **view → board**, **view → moves**, **view → captures** or **routes → 1 → data** in chess. Seat, revision, undo availability and any pending request or result come from the same match controls as the screen. **Playback** and **UI** show the live Forma counters. After a named motion runs, **Motion → nodes** shows its outstanding playback nodes, clocks, elapsed times and poses where available.

**Strata** reads the trusted local session. Option-click e2, then open **Strata** to see square #15. If the tab is already open, picking a square goes directly to it. The square owns the fields. A move changes its contents. **Changes** lists writes, creation and removal evidence for that identity. Follow a reference to another live object or open a list to inspect its members. The board uses the same numeric `entity` property to draw and identify a square. Other games can use that property for direct picking. Objects with no UI representation are still listed.

Use **Root → Objects** for the complete live set. In chess, #1 is White, #2 is Black and #3 through #66 are the board squares. The players have no square of their own. The inspector uses a mounted label when available, then the game’s optional `entityNames` table keyed by Strata identity. Chess shares its player names with the turn display. **Fields**, **Definitions** and **Rules** come from the declaration passed to Strata when the session opens. **Records** reads the frozen catalog, including the symbol graph when present. **Lookups**, **Storage** and **Retention** show the engine's own reports. Trusted inspection can reveal game state outside the active participant’s view. Only the development host has this access. Game controls still expose the participant view.

**Trace** lists the most recent actions with the facts they produced. Start a fresh chess game and play e2–e4, d7–d5, e4 takes d5. Open the latest **begin Move → Captured**. The same fact appears under **Journal → finish Move**. Follow **source**, **target** or **square** to the square in Strata, then **UI** to see its current attachments. The event retains the original attacker and victim IDs even after the position changes.

A movement rule describes how a piece can move. A fact describes what happened this time. The pawn's `Move.Attack` is one movement rule. A knight taking a piece and a pawn taking en passant also produce [Captured](../examples/chess/rules/capture.lua). For en passant, **square** is where the victim stood, and **target** is the landing square. **step** follows the recorded movement use for the chosen ability. The [participant history](../examples/chess/surface.lua) publishes captures with receipts. A presentation can consume those outcomes. Chess currently attaches a rebound to rejected drops and has no capture animation.

Open **begin Move → begin ValidateMove** to follow the actual nested calls. Open **Occurrence** for named inputs, field changes or a result. **Explanation** asks Strata for the surrounding calls, effects, amendments and outcome. **Parent** follows the recorded caller. **Journal** shows individual entries newest first. **Diagnostics** appears when the session has a retained report.

The [trace reader](strata/trace.lua) indexes the existing journal in batches. It cannot reconstruct expired payloads, transient operations or an input the UI rejected before submission. A rejected drag may play a motion without producing a Strata call. Undo and restart discard navigation into the previous session. Inspection leaves the active match unchanged. Participant previews run on forks and configuration trials open separate matches.

### Follow a relationship

The open tree stays above its children as you scroll. Mint marks the active branch. Click an ancestor to jump to it or click the active branch to move up. **Up** follows the tree. **Back** retraces the last navigation, including a link into another tab. Each tab remembers its own location. **Root** returns to the top of the tree. Scroll the entire list with the wheel or drag the scrollbar. **Back** also restores the scroll position. Resize to widen the columns or see more of the tree.

Follow **Packet** on a retained journal member to see its opening, then **Members** to see the direct contributions. **Enclosing packet** climbs one level from a nested opening. Inspector uses trusted journal evidence. A participant can follow only the packet links the game chooses to publish.

Try **Trace → Journal** after a legal move. Open a **finish InCheck** event and its **Occurrence**. The tree shows the calling move and the opening **begin InCheck**, even when you came directly from the journal. Calls are blue, writes amber and returns violet. Follow **parent** to the caller or **subject** on a write to the affected object. Open **Occurrence → inputs** on a move and follow **source** or **target** to the square. Strata’s declared input types distinguish references from ordinary numbers.

An object’s **UI** links lead to the mounted visits representing it. A visit’s **entity** field opens the object. **Changes** leads back into the recorded evidence. Rows pointing to the same object light up together. The [host](inspection/browser.lua) refreshes the current page after a draw five times per second and on hover changes. All destinations stay in the host. The window receives the open branch, temporary highlight groups and a bounded range of rows around the viewport. Forma keeps one scrollbar for the full list as the range changes. After updating an older SDK, run `qntk build` once for the new live identity lookup.

## What loops

The [inspector host](host/preview.lua) keeps the last invocation for each of the 16 most recent target and attachment pairs played through the screen’s `playMotion` function. Ready entries appear first in **Motion**. Opening an entry selects it. Playback starts only when requested. The capture holds the original geometry and timing inputs in the game process. Each pass resolves the current recipe on the same visit and starts a fresh Forma run. The host never replays a mouse release or submits a move. A change of decision, cancellation or retired target invalidates the capture. Picking another object stops the loop.

This works for finite attached motions such as the chess rebound. Independent sprite clocks and arbitrary calls to the raw Forma player are outside this capture path.

## How the inspector fits into QNTK

QNTK includes the inspector for game authors. The `qntk dev` command loads its [entry point](launch/qntk.lua) around the [framework](../qntk/README.md). Games use the same declarations with or without the inspector. A game distribution can omit the inspector and its local presets.

## Responsibility and authority

- **The runtime owner** supplies the facts and the supported operations. Forma owns mounted visits, behavior attachments, numeric motion contracts and playback. Strata owns rules and their evidence. Porta owns participant permissions. Memoria verifies and publishes saved records.
- **The [inspector host](host/)** resolves live references, checks the current target and submits changes through the owning API. The companion receives detached values and sends scoped requests. Display paths, labels and positions in a list cannot authorize writes. Do not accept arbitrary Lua from a tool window.
- **The [companion window](window/)** uses Forma controls to present the tree, values, units, constraints and changes. The host manages the [connection](connection/) and starts the window in a separate process.
- **The game** owns policy and authored values. A parameter’s definition should supply its validation and presentation metadata once. A function can supply a computed duration. Expose its declared inputs when available and leave opaque calculations alone.

The desired edit policy depends on the owner. Paint may change immediately, a bound motion takes new values on its next invocation, a structural edit may need a remount and rule changes may require a fresh scenario. Derived evidence is read-only. Preview should never advance a match or grant the editor a participant’s authority.

## How motion editing works

The [chess profile](../examples/chess/ui/motion/profile.lua) attaches a composed rebound through [pickup](../examples/chess/ui/pickup.lua). Previously a new recipe could be previewed, but the mounted square continued to return its original attachment. The [Forma visit](../libs/forma/docs/using-components.md#attaching-drag-behavior) can now publish a replacement just for that visit. The [motion owner](../libs/forma/docs/prefabs.md#compose-motion) describes its adjustable numeric fields.

A trusted development host can use the following after drawing a screen. Coordinates are local to the Forma root. The example chooses chess's named attachment. A frontend should obtain names from discovery and keep a single editor open for the selected visit until reset or dismissal.

~~~lua
local Motion = require("inspector.motion")
local list = Motion.discover(screen.ui)
local key, owner = screen.ui:hit(x, y, "action")
local editor = assert(Motion.open(owner, "rejected_drop"))
local state = assert(editor:inspect())
local height = state.tree.children.landing.fields.height
assert(editor:set("landing.height", height.value * 2))
assert(editor:reset("landing.height"))
~~~

Discovery covers presented action regions. Each tree follows the actual child options. A field reports the recipe value, constructor default, explicitness and applicable limits before invocation-specific values are bound. The editable subset includes numeric duration and speed, impact compression amount, stretch, volume and landing height. Timings use seconds before speed is applied. The scripted flight duration remains untouched.

An edit applies to one mounted owner. Repeated uses and sibling visits remain independent. An active run finishes its original plan. A failed patch leaves every field unchanged. Reset restores the original recipe or removes one override. Replacing the attachment elsewhere or unmounting the visit invalidates outstanding edits.

## Keeping changes

1. **Live edit** changes the current attachment. No disk write occurs.
2. **Local preset** stores only the numeric overrides in a separate [Memoria record](motion/preset.lua). The host explicitly selects the store, format, key and receiving visit. Load an existing record before saving. Preserve conflicts for the developer to resolve.
3. **Apply to project** is planned. Show the authored target, affected uses and diff. Save only to an explicitly designated configuration owner. Keep local overrides and match checkpoints out of production assets. Avoid rewriting arbitrary Lua expressions.

~~~lua
local preset = require("inspector.motion.preset")(developmentStore, "drop")
local values, issue = preset:load()
if values then
    assert(editor:apply(values))
elseif issue.code ~= "missing" then
    error(issue)
end
-- After editing, save only on an explicit request.
assert(preset:save(assert(editor:inspect()).overrides))
~~~

## Next acceptance case

Scrub a captured rebound to compare the same point in two versions of an edit. Compare one-visit edits with an explicit shared-definition edit before offering project writeback. See [outstanding work](../current/work.md#qntk-inspector) for separate acceptance cases.
