# Strata API map

[Handbook](README.md) · [Subject index](index.md) · [Host contract](../api.md)

Start with the decision you want to make. Each entry names a few useful calls and links to an executable example or comparison. A passing example demonstrates that case. It cannot establish every combination of those calls.

Use `Prose = require("lua.prose")` for a configured reader, `bind = require("lua.viewer")` for a player endpoint and `Player = require("lua.player")` to read a decision page. Names beginning with `st_` belong to the native C header.

**Where does the work happen?** Lua authors build a rulebook. The native runtime evaluates the admitted programs, owns the live match and journals accepted changes. A trusted host can inspect the match and decide what each player may see. Game policy can compile to the very same instructions as a reusable mechanic.

In this map, `a` is `lua.author`, `D` is `lua.standard.definition`, `R` is `lua.standard.rulebook`, `C` is `lua.standard.content` and `S` is `lua.standard`. Load each with `require`. Use `Engine` for `lua.strata` and `s` for an open session.

## Define a game

Lua builds definitions before play. The native catalog checks signatures, types and program access. A game's published vocabulary depends on the operations that its author exports.

- **State and identity** · Declare fields, seed entities and distinguish a live reference from an identity that survives retirement. `st_field` `st_entity` `a.id` `a.live` [Example](../../tests/features/world.lua)
- **Concepts and relationships** · Define eligible objects and relative roles such as an enemy of a particular player. `R.concept` `R.relation` `S.Selection.selector` [Example](../../tests/features/rulebook.lua)
- **Typed actions** · Declare related actions, validate their inputs and follow an attack through a shield rule. `S.Action` `S.Concept` `S.Parameter.integer` `S.Symbols.explain` [Example](../../tests/features/contract_damage_shield.lua)
- **Commands and actions** · Separate an external request from the shared action that enforces requirements and publishes consequences. `D.command` `R.action` `D.fact` `D.rule` [Example](../../tests/features/rulebook.lua)
- **Ability vocabulary** · Inspect exported signatures and known requirements with semantics enabled. Check the ability package before play. `D.export` `C.describe` `C.check` `C.install` [Example](../../tests/features/semantics.lua)
- **Composition and dispatch** · Combine declarations once and route a typed key to a declared operation. Keep game policies in the rulebook. `S.compose` `D.route` `a.dispatch` [Example](../../tests/features/dispatch.lua)
- **Structured prose** · Map authored phrases to published operations through a declared vocabulary and bindings. Free-form text needs its own interpretation. `Prose.new` `reader:parse` `reader:ability` [Example](../../tests/features/prose.lua)

## Model the world

Standard builders compile structures into native fields, constraints and queries. The game chooses what membership, movement, control and departure mean.

- **Players and seats** · Declare participants, eligibility and succession. Team rules and elimination belong to the game. `S.Participants.define` `a.actor` `s:get` [Example](../../tests/features/participants.lua)
- **Zones and collections** · Give ordered locations capacity and exclusivity. Move a member under the declared constraints. `S.Zone.define` `S.Zone.field` `S.transfer` [Example](../../tests/features/inventory.lua)
- **Attachments** · Associate an object with a host, follow selected fields and retain evidence through transfer or release. `S.Relationship.define` `S.Attachment.define` [Example](../../tests/features/attachment.lua)
- **Templates, tokens and copies** · Allocate a new identity, inherit selected values and inspect parentage. The game decides when an object retires. `S.Creation.define` `S.Creation.inspect` `a.retire` [Example](../../tests/features/creation.lua)
- **Grid and range** · Project a directional footprint or test one position. Define occupancy, visibility and movement permissions separately. `S.Space.grid` `S.Space.pattern` `S.Space.project` [Example](../../tests/features/pattern.lua)
- **Grants and temporary rules** · Attach behavior to its source, determine applicability and expire or spend the binding. `S.Bindings.assign` `S.Bindings.consume` `S.Bindings.expire_source` [Example](../../tests/features/binding_origin.lua)

## Run the loop

A clock describes where play is. Priority describes who may act. The work queue describes what waits. A player can still owe a pass when that queue is empty. [Preview resolution](../../tests/features/retarget.lua) to check a pending operation against live targets.

- **Match and clock** · Nest stages, select overlapping groups, inspect active visits and hold progression for work or input. `S.Time.clock` `S.Match.install` `S.Match.inspect` [Example](../../tests/features/clock_visits.lua)
- **Conditional progression** · Preview a branch, insert a declared sequence and return to its saved destination across nested choices. `S.Time.preview` `S.Time.choice` `s:record` [Example](../../tests/features/clock_routes.lua)
- **Duration and schedules** · Count named occurrences or scope boundaries. Renew a deadline, repeat a delivery or queue separate grants per subject. `S.Time.duration` `S.Time.schedule` `S.Time.expiration` [Example](../../tests/features/handbook_loop.lua)
- **Priority and agreement** · Rotate eligible responders and bind consent to a frame, work revision and optional stage or scope opening. `S.Priority.define` `S.Priority.windows` [Example](../../tests/features/priority_visits.lua)
- **Stack and resolution** · Address pending work by handle, inspect its position and resolve one or many entries using an authored order. `a.queue` `a.work_at` `a.resolve_at` `R.resolution` `S.Timing.resolver` [Example](../../tests/features/resolution.lua)
- **Timing profiles** · Combine requested or event activation with queued or immediate execution. State maintains a contribution. Proposals can transform. `S.Timing.define` `S.Timing.library` `S.Timing.request` [Example](../../tests/features/ability_timing.lua)

## Declare and pay

Each step can have its own authority and moment of commitment. Record which decision belongs to which declaration before a response changes the world.

- **Declaration** · Bind timing, cost, targets, work and handoff. Inspect how far an attempt progressed. `S.Declaration.define` `S.Declaration.inspect` [Example](../../tests/features/declaration.lua)
- **Targets and selection** · Bind a subject at declaration or choose during resolution. Recheck eligibility after input, including when the subject is pending work. `S.Selection.choose` `S.Selection.define` `a.offer_event` [Example](../../tests/features/work_select.lua)
- **Yield and resume** · Pause the current execution, ask the authorized chooser and distinguish an explicit decline from an invalid answer. `a.prompt` `a.may` `s:answer` `s:decline` [Example](../../tests/features/yield.lua)
- **Composed payment** · Combine costs, ask a payer during resolution and inspect the outcome for that work. `S.Payment.All` `S.Payment.Any` `S.Payment.Resolution` `S.Payment.inspectResolution` [Example](../../tests/features/resolution_payment.lua)
- **Obligations** · Track a deferred balance through delegation and recheck the supplier when play resumes. `S.Payment.Obligation` `S.Payment.inspectObligation` [Example](../../tests/features/obligation_accounts.lua)
- **Compensation** · Author a permitted reversal against a receipt. Preserve unrelated changes that happened after payment. `S.Payment.reversal` `S.Payment.Resource` [Example](../../tests/features/payment_reversal.lua)

## Intervene and settle

An observed event, a reaction earned from it and the work eventually admitted can have different identities. Follow each through its own evidence.

- **Permission and veto** · Choose which exception authorizes a proposal. Attribute its use and retain a reason for a veto. `R.permission` `R.explain` `S.Veto` [Example](../../tests/features/arbitration.lua)
- **Replacement and redirection** · Reconsider applicable replacements as the proposal changes. Check the effective destination. `S.replacement` `R.redirect` `a.original` [Example](../../tests/features/replacement_live.lua)
- **Continuous modifiers and prevention** · Compute standing contributions separately from consuming finite protection on an occurrence. `S.Modifiers.define` `S.Prevention.occurrence` [Example](../../tests/features/occurrence_prevention.lua)
- **Editing pending abilities** · Copy work with provenance, retarget it, transfer control or change its program under declared authority. `a.copy_pending` `a.retarget_at` `a.handoff_at` `S.Program.define` [Example](../../tests/features/program_composition.lua)
- **Observation and admission** · Capture the cause and eligible source before treatment. Apply survival and ordering rules when admitting reactions. `S.Timing.events` `S.Timing.inspectCapture` `S.Timing.inspect` [Example](../../tests/features/admission_waves.lua)
- **Settlement and termination** · Group related facts, classify affected objects, apply consequences to stability and close outstanding play. `a.together` `S.Settlement.define` `S.Settlement.terminal` [Example](../../tests/features/settlement_batch.lua)

## Host and inspect

The trusted session can read private evidence. Publish a restricted view for each player. The application owns transport and durable storage. See [reachable positions](testing.md#explore-reachable-positions), [private prerequisites](../players.md#keep-a-prerequisite-private) and [nested intervals](../standard.md#nested-history-intervals).

- **Admission and diagnostics** · Check declarations, inspect errors and explore reachable positions for stalled requests. `Engine.check` `Engine.open` `s:diagnostic` `s:explore` [Example](../../tests/features/verification.lua)
- **Legality and projection** · Check proposed commands, read reasons and project approved values. A display query and a speculative execution have different costs. `s:probe` `s:viability` `s:project_many` [Example](../../tests/features/decisions.lua)
- **Player interaction** · Bind a viewer to one actor, read their choices and submit the row they selected. `bind` `Player.read` `page:choices` `page:preview` `page:submit` [Example](../../tests/features/player_decisions.lua)
- **Indexed state and history** · Query fields, causal context and events within exact or nested intervals. `a.lookup_pair` `a.history_by` `s:context` `S.History.previous` `S.History.interval` [Example](../../tests/features/keyed_history.lua)
- **Failure and recovery** · Read a work item's disposition and its specific issues. A recovered failure can coexist with successful work. `s:work_state` `s:work_issue` `a.recover` [Example](../../tests/features/loop_outcomes.lua)
- **Branch, save and replay** · Fork for analysis or restore pending decisions with matching definitions. Cross-version save compatibility is unproven. `s:fork` `s:save` `s:restore` `s:replay` [Example](../../tests/features/interrupt.lua)
