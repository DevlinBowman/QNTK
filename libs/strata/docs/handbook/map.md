# Strata API map

[Handbook](README.md) · [Subject index](index.md) · [Host contract](../api.md)

Start with the decision you want to make. Each entry names a few useful calls and links to an executable example or comparison. A passing example demonstrates that case. It cannot establish every combination of those calls.

Use `Prose = require("lua.prose")` for a configured reader, `bind = require("lua.viewer")` for a player endpoint and `Player = require("lua.player")` to read a decision page. Names beginning with `st_` belong to the native C header.

**Where does the work happen?** Lua authors build a rulebook. The native runtime evaluates the admitted programs, owns the live match and journals accepted changes. A trusted host can inspect the match and decide what each player may see. Game policy can compile to the very same instructions as a reusable mechanic.

Load `local S = require("lua.standard")` and browse the [standard library by purpose](../standard-calls.md). Use `S.Move` or `S.Space.Move` wherever this map uses `S.Space.movement.move`. The abbreviations `a`, `D`, `R` and `C` refer to `S.Author`, `S.Definition`, `S.Rulebook` and `S.Content`. Use `Engine` for `require("strata")` and `s` for an open session.

## Define a game

Lua builds definitions before play. The native catalog checks signatures, types and program access. A game's published vocabulary depends on the operations that its author exports.

- **State and identity** · Declare fields, seed entities and distinguish a live reference from an identity that survives retirement. `st_field` `st_entity` `a.id` `a.live` [Example](../../tests/features/state/indexes/world.lua)
- **Concepts and relationships** · Define eligible objects and relative roles such as an enemy of a particular player. `R.concept` `R.relation` `S.Selection.selector` [Example](../../tests/features/authoring/actions/rulebook.lua)
- **Typed actions** · Declare related actions, validate their inputs and follow an attack through a shield rule. `S.Action` `S.Concept` `S.Parameter.integer` `S.Symbols.explain` [Example](../../tests/features/intervention/proposals/contract_damage_shield.lua)
- **Commands and actions** · Separate an external request from the shared action that enforces requirements and publishes consequences. `D.command` `R.action` `D.fact` `D.rule` [Example](../../tests/features/authoring/actions/rulebook.lua)
- **Ability vocabulary** · Inspect exported signatures and known requirements with semantics enabled. Check the ability package before play. `D.export` `C.describe` `C.check` `C.install` [Example](../../tests/features/authoring/content/semantics.lua)
- **Composition and dispatch** · Combine declarations once and route a typed key to a declared operation. Keep game policies in the rulebook. `S.compose` `D.route` `a.dispatch` [Example](../../tests/features/timing/reactions/dispatch.lua)
- **Structured prose** · Map authored phrases to published operations through a declared vocabulary and bindings. Free-form text needs its own interpretation. `Prose.new` `reader:parse` `reader:ability` [Example](../../tests/features/authoring/content/prose.lua)

## Model the world

Standard builders compile structures into native fields, constraints and queries. The game chooses what membership, movement, control and departure mean.

- **Players and seats** · Declare participants, eligibility and succession. Team rules and elimination belong to the game. `S.Participants.define` `a.actor` `s:get` [Example](../../tests/features/match/participants/participants.lua)
- **Zones and collections** · Give ordered locations capacity and exclusivity. Move a member under the declared constraints. `S.Zone.define` `S.Zone.field` `S.transfer` [Example](../../tests/features/space/grid/inventory.lua)
- **Attachments** · Associate an object with a host, follow selected fields and retain evidence through transfer or release. `S.Relationship.define` `S.Attachment.define` [Example](../../tests/features/state/attachments/attachment.lua)
- **Templates, tokens and copies** · Allocate a new identity, inherit selected values and inspect parentage. The game decides when an object retires. `S.Creation.define` `S.Creation.inspect` `a.retire` [Example](../../tests/features/state/creation/creation.lua)
- **Move on a grid** · Declare a grid zone and move one occupant. Compare offered destinations with blocked and committed moves. `S.Space.movement.move` `S.Space.movement.place` `S.Space.movement.exchange` [Example](../../tests/features/space/grid/contract_direct.lua)
- **Grid and range** · Project a directional footprint or test one position. Define occupancy, visibility and movement permissions separately. `S.Space.grid` `S.Space.pattern` `S.Space.project` [Example](../../tests/features/space/patterns/pattern.lua)
- **Grants and temporary rules** · Attach behavior to its source, determine applicability and expire or spend the binding. `S.Bindings.assign` `S.Bindings.consume` `S.Bindings.expire_source` [Example](../../tests/features/intervention/bindings/binding_origin.lua)

## Run the loop

A clock describes where play is. Priority describes who may act. The work queue describes what waits. A player can still owe a pass when that queue is empty. [Preview resolution](../../tests/features/targets/bindings/retarget.lua) to check a pending operation against live targets.

- **Match and clock** · Nest stages, select overlapping groups, inspect active visits and hold progression for work or input. `S.Time.clock` `S.Match.install` `S.Match.inspect` [Example](../../tests/features/match/clock/clock_visits.lua)
- **Conditional progression** · Preview a branch, insert a declared sequence and return to its saved destination across nested choices. `S.Time.preview` `S.Time.choice` `s:record` [Example](../../tests/features/match/clock/clock_routes.lua)
- **Duration and schedules** · Count named occurrences or scope boundaries. Renew a deadline, repeat a delivery or queue separate grants per subject. `S.Time.duration` `S.Time.schedule` `S.Time.expiration` [Example](../../tests/features/match/scheduling/handbook_loop.lua)
- **Priority and agreement** · Rotate eligible responders and bind consent to a frame, work revision and optional stage or scope opening. `S.Priority.define` `S.Priority.windows` [Example](../../tests/features/match/priority/priority_visits.lua)
- **Stack and resolution** · Address pending work by handle, inspect its position and resolve one or many entries using an authored order. `a.queue` `a.work_at` `a.resolve_at` `R.resolution` `S.Timing.resolver` [Example](../../tests/features/timing/execution/resolution.lua)
- **Timing profiles** · Combine requested or event activation with queued or immediate execution. State maintains a contribution. Proposals can transform. `S.Timing.define` `S.Timing.library` `S.Timing.request` [Example](../../tests/features/timing/execution/ability_timing.lua)

## Declare and pay

Each step can have its own authority and moment of commitment. Record which decision belongs to which declaration before a response changes the world.

- **Declaration** · Bind timing, cost, targets, work and handoff. Inspect how far an attempt progressed. `S.Declaration.define` `S.Declaration.inspect` [Example](../../tests/features/timing/execution/declaration.lua)
- **Targets and selection** · Bind a subject at declaration or choose during resolution. Recheck eligibility after input, including when the subject is pending work. `S.Selection.choose` `S.Selection.define` `a.offer_event` [Example](../../tests/features/queue/selection/work_select.lua)
- **Yield and resume** · Pause the current execution, ask the authorized chooser and distinguish an explicit decline from an invalid answer. `a.prompt` `a.may` `s:answer` `s:decline` [Example](../../tests/features/player/prompts/yield.lua)
- **Composed payment** · Combine costs, ask a payer during resolution and inspect the outcome for that work. `S.Payment.All` `S.Payment.Any` `S.Payment.Resolution` `S.Payment.inspectResolution` [Example](../../tests/features/payment/consent/resolution_payment.lua)
- **Obligations** · Track a deferred balance through delegation and recheck the supplier when play resumes. `S.Payment.Obligation` `S.Payment.inspectObligation` [Example](../../tests/features/payment/accounts/obligation_accounts.lua)
- **Compensation** · Author a permitted reversal against a receipt. Preserve unrelated changes that happened after payment. `S.Payment.reversal` `S.Payment.Resource` [Example](../../tests/features/payment/settlement/payment_reversal.lua)

## Intervene and settle

An observed event, a reaction earned from it and the work eventually admitted can have different identities. Follow each through its own evidence.

- **Permission and veto** · Choose which exception authorizes a proposal. Attribute its use and retain a reason for a veto. `R.permission` `R.explain` `S.Veto` [Example](../../tests/features/intervention/permissions/arbitration.lua)
- **Replacement and redirection** · Reconsider applicable replacements as the proposal changes. Check the effective destination. `S.replacement` `R.redirect` `a.original` [Example](../../tests/features/intervention/proposals/replacement_live.lua)
- **Continuous modifiers and prevention** · Compute standing contributions separately from consuming finite protection on an occurrence. `S.Modifiers.define` `S.Prevention.occurrence` [Example](../../tests/features/intervention/proposals/occurrence_prevention.lua)
- **Editing pending abilities** · Copy work with provenance, retarget it, transfer control or change its program under declared authority. `a.copy_pending` `a.retarget_at` `a.handoff_at` `S.Program.define` [Example](../../tests/features/queue/programs/program_composition.lua)
- **Observation and admission** · Capture the cause and eligible source before treatment. Apply survival and ordering rules when admitting reactions. `S.Timing.events` `S.Timing.inspectCapture` `S.Timing.inspect` [Example](../../tests/features/timing/execution/admission_waves.lua)
- **Settlement and termination** · Group related facts, classify affected objects, apply consequences to stability and close outstanding play. `a.together` `S.Settlement.define` `S.Settlement.terminal` [Example](../../tests/features/settlement/settlement_batch.lua)

## Host and inspect

The trusted session can read private evidence. Publish a restricted view for each player. The application owns transport and durable storage. See [reachable positions](testing.md#explore-reachable-positions), [private prerequisites](../players.md#keep-a-prerequisite-private) and [nested intervals](../standard.md#nested-history-intervals).

- **Admission and diagnostics** · Check declarations, inspect errors and explore reachable positions for stalled requests. `Engine.check` `Engine.open` `s:diagnostic` `s:explore` [Example](../../tests/features/authoring/content/verification.lua)
- **Legality and projection** · Check proposed commands, read reasons and project approved values. A display query and a speculative execution have different costs. `s:probe` `s:viability` `s:project_many` [Example](../../tests/features/player/decisions/decisions.lua)
- **Player interaction** · Bind a viewer to one actor, read their choices and submit the row they selected. `bind` `Player.read` `page:choices` `page:preview` `page:submit` [Example](../../tests/features/player/decisions/player_decisions.lua)
- **Indexed state and history** · Query fields, causal context and events within exact or nested intervals. `a.lookup_pair` `a.history_by` `s:context` `S.History.previous` `S.History.interval` [Example](../../tests/features/history/projection/keyed_history.lua)
- **Failure and recovery** · Read a work item's disposition and its specific issues. A recovered failure can coexist with successful work. `s:work_state` `s:work_issue` `a.recover` [Example](../../tests/features/outcomes/grouping/loop_outcomes.lua)
- **Branch, save and replay** · Fork for analysis or restore pending decisions with matching definitions. Cross-version save compatibility is unproven. `s:fork` `s:save` `s:restore` `s:replay` [Example](../../tests/features/player/prompts/interrupt.lua)
