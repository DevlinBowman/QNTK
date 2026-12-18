# Connect a player

[Documentation](README.md) · [Trusted host reference](lua.md) · [Working two-player example](handbook/players.md)

Strata's Lua viewer creates an **endpoint** for one actor in one session. The host decides who controls that actor and which information to publish. The game defines legal actions. A client receives a view and submits one of its offered decisions.

## Describe a public route

With `local S = require("lua.standard")`, declare `S.Route "Send" {source="origin", target={input="dest", as="to"}, choice="rate"}`. Use `:candidates(session, selectors)` to combine the game’s source list, target query and optional choice list. The viewer still checks the complete command. Use `reference=true` for viewer-scoped identifiers. `S.View.incoming` indexes query matches by target.

Use `route:history(key, event)` for events with the same inputs or `S.View.facts(key, event, describe)` for a custom projection. Returning nil from `describe` omits the row. Add `:withReceipts()` to opt a history field into revision evidence. Bind `local evidence = S.View.receipts(surface)` once and call `evidence(page.state, revision)` with the viewer’s freshly read state after submission. The selector returns detached visible rows and rejects a mismatched revision. It is absent when no field opts in. See the [standalone surface test](../tests/features/player/decisions/contract_player_surface.lua).

## Follow a published cause

A receipt identifies what appeared during one submission. To distinguish repeated invocations and follow their effects across a pause, use `:withReceipts{causes=allow}`. For each visible result, `allow(cause, actor, session, result)` must return true for each ancestor the viewer may learn about. Approval reveals the ancestor’s existence, opaque identity and revision. Its name and arguments stay private. A completed call can also disclose its own opening as `evidence.invocation`. Without this opt-in the field carries no causal links.

`session:ancestry(event)` supplies the same retained path as `session:explain(event)` without scanning all effects. It respects chain and interrupt boundaries and skips expired payloads. The resulting `row.evidence.causes` lists approved links nearest first. Pass a link’s `occurrence`, a published fact’s occurrence or an approved invocation to `S.View.consequences(surface, page.state, occurrence)`. It returns detached rows from that viewer’s currently presented history across revisions. The [public causes test](../tests/features/history/causes/contract_public_causes.lua) covers repeated calls, a triggered fact, suspension, disclosure and replay.

## Bind the player on the host

```lua
local bind = require("lua.viewer")
local endpoint = bind(session, actor, surface)
local Player = require("lua.player")
local page = assert(Player.read(endpoint))
```

In this pattern `session` is the running match and `actor` is a live entity chosen by the host. A **surface** is a table specifying what to show. Keep the endpoint between messages so its references and retry receipts stay consistent.

| Surface entry | What the author supplies | What the viewer does |
| --- | --- | --- |
| `fields` | The public fields and queries for this view | Reads projections, applies field visibility and translates typed references |
| `candidates` | A list of commands or a function returning proposals | Offers attempts or probes proposals under public legality |
| `preview` | Fields safe to disclose in a forecast | Projects the result of an isolated attempt |
| `requestContext` | Optional function of session, actor and the trusted offer | Returns detached `request.context` only to the current chooser |
| `contextReferences` | Context keys containing identities, such as `{"device",{key="resolving",kind="work"}}` | Translates those fields with the same opaque references as the current view |
| `describe` | Optional public descriptions of offered objects | Attaches details keyed by the published choice |
| `feedback` | Optional mapping of selected refusals to public codes | Publishes approved feedback without raw arguments |

Use a list for fixed commands, for example `candidates={"Pass", "EndTurn"}`. A proposal with arguments can use the names in its command declaration, such as `{command="Take", args={amount=2}}`. Omit candidates for a view that only displays information or answers requests.

A field or query uses its declared name as its output key unless you supply `key`. Use `{query="Team"}` to show the query result, including a list of opaque references. Add `fields={"health"}` for a row per visible team member, each with its reference and projected health. Select only queries whose answers the actor may know.

For expensive route details, a candidate may supply `present(data)`. The viewer passes a copy of its data after the route is offered and translates the returned references with the candidate’s `references`. This callback is skipped for blocked candidates. Keep rejection metadata in the original data. Expandable routes can be offered before their children are checked. A surface remains responsible for what it discloses at that point.

A host can supply an alternative probe or an expandable route. In those cases an offer can describe a partial decision. The command still enforces its rules at submission. See [route behavior](api.md#player-messages).

## Keep a prerequisite private

Hiding a field still lets a player deduce its value if a button appears only when the field is true. The default policy, `disclosure="offered"`, keeps private legality out of discovery. Choose `disclosure="legal"` only when command availability is public. For a hidden prerequisite, let the player attempt the command in both states.

```lua
local surface = {
    candidates = {"Challenge"},
}
```

Under this policy the viewer lists the supplied attempts directly. Use `offer={query="PublicWindow", args={}}` on a candidate to restrict its presence to a public condition. The game defines that query. Keep candidate generation, expanded choices, labels and data independent of hidden facts. The command still checks the complete rules on submission. A refusal returns `unavailable`. Acceptance itself is observable, so a game that must conceal even that distinction needs a publicly identical action in both states.

This policy suppresses previews, including answer previews, and omits mapped feedback and takeback hints. For a mixed surface, `offer=true` or an offer query protects an individual candidate. Expanded children inherit the parent’s protection. Use the surface policy when a whole interaction is sensitive. The legacy `probe` option requires public legality. When migrating a surface, explicitly choose public legality to keep command filtering and forecasts, or replace its probes with public offer queries. Compare [both hidden states](../tests/features/player/decisions/offered_routes.lua).

## Submit an offered command

Render `page.state.view`. Attach each row from `page.rows` to its button. A label may appear on several buttons, so keep the actual row selected by the player.

```lua
local function choose(page, selected)
    if selected.more then
        local branch, reason = page:choices(selected)
        if not branch then return nil, reason end
        return branch.routes
    end
    return page:submit(selected)
end
```

Expanded rows belong to the same page. Use that page to preview or submit a child. A route marked `direct` can also be submitted without expanding. An identical submission from the same page reuses its receipt. Read a fresh page after success or a stale view. Keep the endpoint bound across reads.

## Preview an answer

When the player owns a prompt, `page.rows` contains the offered answers, including a decline row where allowed. Each row carries its own answer value. The underlying request is available as `page.state.request`. Commands offered during a prompt remain in `page.state.routes`.

```lua
local forecast, reason = page:preview(selected)
if forecast then
    display(forecast.view)
end
```

The preview runs on a fork. After confirmation use `page:submit(selected)`. For a numeric prompt with more than 1,024 values, Strata supplies `page.range.min` and `page.range.max` instead of allocating a button for each value. Pass `{value=chosenNumber}` to preview or submit. A permitted decline remains available in `page.rows`.

When a route or request carries `preview=false`, skip the forecast and submit directly. The endpoint retains up to 32 successful projections for the current actor and revision. Repeating a preview returns a detached copy. Changing the revision or revealing new references by expanding a route invalidates the cache. A malformed selection, an out-of-range number or a route with `preview=false` is rejected before forking. Submission always checks the live session.

The host can publish information about the choice itself through `requestContext`. Declare every reference field in `contextReferences`. The context callback runs once when the chooser's view is built. Keep its output limited to authorized facts. In particular, an offer can describe different work from the operation currently resolving. The host can use `session:work_of(session:event(offer.id))` to identify that enclosing resolution separately from `offer.work`.

## Message reference

Use the wire protocol directly for a custom transport or durable receipts across restarts. `lua.player` handles these fields for a live Lua endpoint. Every message includes `version=1`. Inputs use the revision of the current view.

| `kind` | Other fields | Success returns |
| --- | --- | --- |
| `view` | None | `revision`, `view`, `routes`, optional `request` and optional `blocked` |
| `choices` | `revision`, `route` with `more=true` on its offer | Routes for the next step of a selection |
| `preview` | `revision`, either `route` or both `answer` and `value` | A projected `view` at the original revision |
| `submit` | Same input fields as preview plus a new nonempty string `id` | Receipt containing `id` and the accepted revision |

A route with `more=true` can be expanded. If it also has `direct=true`, the player may submit it immediately and let the game ask for targets later. A new revision invalidates old routes and selections. On `stale view`, read again and let the player choose from the fresh offers.

## Review what leaves the host

1. Bind the actor on the host. Send only detached messages. Keep the session, arguments, raw journal, diagnostics and checkpoint bytes private.
2. Let the viewer translate typed fields and choices. For custom projections and nested route data, [mark references explicitly](api.md#player-messages).
3. Check whether a label, route's presence, refusal or preview could disclose a hidden fact. Map only [approved refusal reasons](decisions.md#publish-only-intended-player-feedback).
4. Rebind after restoring a session. If an object becomes concealed and visible again between reads, reset its viewer binding when the game requires identity continuity to end.
