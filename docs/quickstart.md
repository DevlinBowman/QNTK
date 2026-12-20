# Build a game against QNTK

[Intent](../INTENT.md) · [Chess](../examples/chess/README.md) · [Architecture](architecture.md)

Choose the QNTK checkout you want to use. The launcher resolves its libraries and native engine from that checkout. Your game can live anywhere. The development launcher supports macOS and Linux with CMake, a C++17 toolchain, LuaJIT and LÖVE 11.x for graphics.

## Try the included game

From the QNTK root, run `./bin/qntk examples/chess`. The launcher builds Strata if it is missing. Use `./bin/qntk test examples/chess` for a headless check.

## Use qntk from any game

Link the launcher once from the SDK root to a directory on your shell's command path. For example, if `~/bin` is on your path, run the following.

```sh
mkdir -p "$HOME/bin"
ln -s "$PWD/bin/qntk" "$HOME/bin/qntk"
```

From the directory containing your game's `main.lua`, choose a command.

| Command | What it does |
| --- | --- |
| `qntk .` | Start the current game in LÖVE. Equivalent to `qntk run .`. |
| `qntk main.lua` | Run a Lua script in its own directory with LuaJIT, without a window. |
| `qntk dev .` | Open the game and [QNTK Inspector](../inspector/README.md#open-the-companion-window) on macOS. |
| `qntk browse .` | [Explore a live headless game](#browse-a-headless-game) in a terminal. |
| `qntk test` | Run the game's `tests/run.lua` with LuaJIT. |
| `qntk build` | Rebuild Strata after a native source change. Works from any directory. |

The link selects the SDK checkout. The directory selects the game. For example, `qntk examples/chess` works from the SDK root. Prefix a directory that shares a command name with `./`, as in `qntk ./test`.

Use whichever libraries you need directly in `main.lua`. Each import works on its own under the launcher.

```lua
local Strata = require("strata")
local Forma = require("forma")
local Porta = require("porta")
local Memoria = require("memoria")
```

For a terminal checker, use `qntk main.lua`. Plain Lua 5.5 lacks the LuaJIT FFI used by Strata. For a desktop game, use `qntk .`. Both commands set the working directory, module paths and native engine for the process. Use game-relative paths such as `loadfile("content/zones.lua")`. LÖVE can leave `arg[0]` unset.

Use `require("qntk").check(compile)` to check a rulebook with the selected engine. It accepts a rulebook or factory and forwards Strata’s validity flag, errors and warnings.

Keep each game in its own repository and use a separate native build directory per checkout. To select a particular revision for one game, call `/path/to/QNTK/bin/qntk .` directly. See [verification and versioning](development.md#using-a-tested-checkout).

## Browse a headless game

From the SDK root run `./bin/qntk browse examples/chess2`. In a game directory run `qntk browse .`. The launcher uses LuaJIT and system ncurses. It hosts its own in-memory match with trusted access to all objects and history. It neither attaches to another process nor reads the desktop save.

Use **Tab** to switch between the menu and the list. Arrows select, **Enter** follows a link, **Left** returns, **/** filters this page, **Space** expands a value and **?** lists the controls. **r** reloads the game from disk. **q** quits.

- Press **a** to inspect the current player's options. **p** plays the selected choice. **x** expands alternatives and **n** answers a numeric prompt. Press **t** to follow the trace and **u** to undo when available.
- Press **d** for declarations, **f** for programs and **o** for live objects. Named zones distinguish values supplied by the user, native defaults and programs generated from the zone. Unknown means the book did not retain enough information to identify the origin.
- A rejected rulebook opens in draft mode. Diagnostics link to available declarations. Objects and history require a successful opening.

Keep graphics imports inside the screen factory so `main.lua` can load without LÖVE. A standalone rulebook can return its factory when `... == "qntk.browse"`. It supports inspection without a player surface.

## What belongs in the game

For a working example of reusable actions and typed concepts, [author a piece](authoring.md).

The [chess entry point](../examples/chess/main.lua) is a complete application bootstrap.

```lua
local qntk = require("qntk")

qntk.run {
    game = require("game"),
    screen = require("ui.screen"),
    background = {.066,.14,.145},
}
```

The [game declaration](../examples/chess/game.lua) names the rules, public surface and game policies. The [screen](../examples/chess/ui/screen.lua) describes a Forma layout and how to interpret actions. Keep the application's window settings and save identity in [conf.lua](../examples/chess/conf.lua).

### qntk.match(game, options)

Open a local human match without a window. For a headless chess test with temporary storage, use the following from the game directory through the launcher.

```lua
local qntk = require("qntk")
local match = assert(qntk.match(require("game"), {
    backend = qntk.memoria.memory(),
}))
local row = match.routes[1]
local forecast = assert(match:preview(row))
assert(match:play(row))
assert(match:undo())
match:close()
```

| Game field | Contract |
| --- | --- |
| `rules(initial)` | Build a fresh Strata rulebook. The optional initial value comes from the host. Restart calls the factory with the default position. |
| `surface` | A [Strata player surface](../libs/strata/docs/players.md) or a function of the current session that returns one. A factory binds fresh closures after restore or undo. |
| `players` | Number of local humans. Defaults to one. |
| `seat(session)` | Choose the active participant, including during prompts. Defaults to seat one. |
| `result(view, routes, request, answers)` | Optional adjudication. Return a truthy result to finish play. |
| `save` | Optional table with `name`, `format` and optional [migrations](#upgrading-saved-games). Enables resume and checkpointing on play, undo and restart. Omit for transient play. |
| `undo` | Set to true to retain one previous position in memory. |

Options supply an existing save directory via `location` or a Memoria `backend` when persistence is enabled. The desktop adapter uses the application's LÖVE save directory under `matches/`. An optional `initial` starts a fresh scenario. An optional `library` overrides the native library path for a host.

A missing checkpoint starts a new game. Other storage failures on open return `nil, code, message, issue`. Invalid configuration or a malformed rulebook raises a Lua error. An accepted move that fails to save restores the previous position. A failed checkpoint on submission, undo or restart returns `nil, code, recoveryError, issue`. The fourth value preserves Memoria’s original diagnostic, including the record key and message. The third is nil when recovery succeeded. A conflicting writer requires reopening the match. Undo history expires on restart or close.

If both the next publication and restoration of the previous page fail, `play` returns `nil, originalIssue, rebindIssue`. The trusted match retains the previous session. There is no active decision until the host repairs the callback and calls `match:recover()`. Closing the match abandons that retry. Treat each issued row, including its public data, as read-only. Keep display decorations in screen state.

### Upgrading saved games

Keep the same save name and give the new rulebook a new format. In `game.save.migrations`, map each supported source format to its reader and a conversion to the current rules. Both headless matches and desktop startup use this declaration.

The reader receives the same `options.initial` as the current rules. Strata checks the exact setup and compiled rules. Supply a compatible starting position.

`convert(legacy, fresh)` gets the restored old session and an isolated current session. Return a session compatible with the current rules or `nil, reason`. Each game decides what must survive. Provide a direct converter for each supported format.

Memoria holds the record lock during conversion. Keep callbacks free of external side effects and avoid writes to the same record. QNTK restores the staged checkpoint against the current rules and builds the first participant decision before Memoria publishes it. Success advances the generation once. Subsequent opens follow normal resume. The previous generation remains in the alternate slot until another save uses it.

Unknown formats return `nil, "format", detail`. A failed read, conversion or preparation leaves the selected generation in place. A lost publication acknowledgement returns `uncertain`. Reopen to discover which generation survived. Only a missing record starts fresh. See the [suspended choice test](../qntk/tests/migrations.lua).

### Decisions and controls

Read `decision`, `revision`, `view`, `seat`, `routes`, `request`, `answers`, `result` and `canUndo` from the match. Pass an original current route or answer to `:preview(row)` for a projected view or `:play(row)` to act. Use `:undo()` and `:restart()` for explicit replacement. Mutations return true on success or `nil, reason` on refusal. Read the current rows again after a change or rollback.

Use `match:controls()` for a local screen. It exposes [Porta’s restricted participant contract](../libs/porta/README.md#bind-a-restricted-participant) and adds match controls, seat and result. The host coordinates checkpointing for every submission. The trusted host retains `match.session`, `match.host` and `match:close()`. Bypassing the match to mutate these handles bypasses its checkpoint and turn policy. For a row with `more`, call `:choices(row)` and use the returned `routes` within this decision. An expandable row is also submittable when marked `direct`. Use the standalone APIs for custom lifecycles, network clients or bots.

Iterate `for first, methods in controls:actions() do` to preserve Porta’s grouped alternatives. During a prompt the iterator covers answers and `controls.routes` still exposes simultaneous commands. A large numeric prompt supplies `controls.range.min` and `controls.range.max`. Capture `local decision = controls.decision` when displaying it. Call `controls:previewAnswer(value, decision)` to inspect a value and `controls:answer(value, decision)` to submit it. Passing the marker protects delayed callbacks across undo or replacement. Omitting it addresses the current prompt. Both preview methods return the projected view, nil and the full preview on success. See the [auction test](../qntk/tests/decisions.lua).

### Inspecting accepted results

On success, `local ok, why, receipt = match:play(row)` returns `true, nil, receipt` after the next decision and any required save succeed. The controls, route selection and input adapter forward this result on submission. Selecting a source or opening a submenu produces no receipt. Check `ok` first because the third return on a failed recovery is a diagnostic.

The receipt carries Porta's submission ID, accepted Strata revision and any public outcome. A game can opt a history field into receipts. Add the field to `surface.fields` once. Public history and the submission result then share its projection.

```lua
local deliveries = Q.View.facts("deliveries","Delivered",function(entry,actor,session)
    if entry.actor~=actor then return nil end
    local calls = session:explain(entry.event).calls
    return {depot="Depot "..entry.inputs.to,started=calls[#calls].revision}
end):withReceipts()
```

In the [courier example](../qntk/tests/matches.lua) the game makes depot labels public. Dispatch opens a prompt at revision 1, so `receipt.evidence.deliveries` is empty. Answering produces a delivery at revision 2. Its `started` field follows Strata's recorded calls back to revision 1. Expose that earlier context only when the viewer may know it.

- Return a table of permitted fields or `nil` to omit an occurrence. A fourth argument to `Q.View.facts` can translate fields in place with `function(row,ref) row.item = ref(row.item) end`. Use the viewer translator for private identifiers. An existing [route history](../tests/integration/transfer.lua) can call `:withReceipts()` directly and reuse its declared reference mapping.
- Opting in reserves `row.evidence`. It carries the producing revision and an opaque viewer-scoped occurrence reference. Two equal results remain distinct. Each receipt includes detached rows from the submitting participant's presented history for that revision, even across a seat change. A removed field stays absent. An empty list means zero visible rows.
- A revision groups work produced during one accepted input. It cannot identify a particular nested call or all future consequences. Opt in with `:withReceipts{causes=allow}` and call `controls:consequences(occurrence)` from the current participant’s screen for [authorized links across revisions](../libs/strata/docs/players.md#follow-a-published-cause). Undo can reuse a revision. Reopening rebuilds history with fresh references. Keep receipt snapshots separate from live permissions.
- Use `:withReceipts{packets=allow}` to publish [execution links](../libs/strata/docs/symbols.md) independently. For a link from `row.evidence.packets`, call `controls:packetMembers(link.occurrence)` for direct members or pass `true` as the second argument to include permitted nested rows. Only the current seat’s published history is available.

### qntk.run(app) and qntk.screen(layout)

Call `run` once from a LÖVE entry point. It installs the window lifecycle, update, keyboard, mouse, gamepad, disconnect, focus and touch callbacks. Configure [shared input intents](input.md) in the optional application input profile. The optional `background` is a LÖVE color. The screen factory receives scoped controls and returns a layout with `width`, `height`, Forma `body`, optional origin `x` and `y`, and an optional `underlay()` painter.

The layout’s optional `input` object can implement `:point(id)`, `:activate(id, intent)` and `:clear()`. All devices address the same Forma action regions. Escape, B and right click cancel selection. Drawing and hit testing share one scaled coordinate system.

For looping animation, assign a Forma clip to a named part of the layout, as in the [chess screen](../examples/chess/ui/screen.lua). The optional `animations` table maps each part name to a clip. QNTK starts playback at mount, advances the Forma player on update and retires playback with the mounted part. An optional layout function `animationRate()` returns the rate for Forma’s default motion clock. Return `0` to pause and `1` to resume from the same pose.

For motion triggered by an interaction, the screen passes `layout.playback(root, player, viewport, playMotion)` a function that plays a named attachment. Call `playMotion(owner, name, use, present)` with a mounted Forma visit, the attachment name and the recipe inputs including the visual target. The function resolves the current recipe and returns the Forma run. Keep the optional `present(run)` callback limited to presenting that run. The [chess pickup](../examples/chess/ui/pickup.lua) uses it to draw the travelling piece. The [inspector](../inspector/README.md#what-loops) can repeat that presentation independently of the original action.

For a custom event loop, use `qntk.screen(layout)` and forward `:update(dt)`, `:draw()`, `:point(x,y)`, `:press(x,y)`, `:leave()` and `:cancel()`. Call `:close()` on the screen and match at shutdown. Requiring QNTK alone installs no callbacks. The lazy fields `qntk.strata`, `qntk.porta`, `qntk.forma` and `qntk.memoria` resolve to the underlying libraries.
