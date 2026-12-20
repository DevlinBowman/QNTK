# Can a game use everything Strata knows?

> Historical references to external game files and commands use the original sandbox layout.

16 December 2026 · [Design requirement](../goal/engine-design.md#iv-ownership-throughout-the-lifetime-of-a-concept) · [Full matrix](ownership-matrix.md) · [Earlier audit](index.md) · [Test adequacy](test-adequacy.md)

**The public API can already answer useful questions about composed actions. The new grouping index removed a scaling failure on the original workload.** The highest remaining risks are what a viewer may learn, whether a question is evaluated at the right moment and how much work a large result requires. Adding a card handler for any of these would put the fix in the wrong place.

## Preconditions during resolution

The [round drain rule](../../tests/support/outcomes/round_drain.lua) checks `All(Opponent, Did(Attack, Round.this))` when a queued ability resolves. Its local `If` uses the existing `a.when` builder for the native `if` instruction. Only an event rule subscribes to life loss in this example. The ability's controller owns the choice and gain even if another player advances the queue.

The [contract](../../tests/features/outcomes/discovery/contract_round_drain.lua) checks that a skipped clause stays skipped, later instructions run, and a round change before resolution changes the answer. The game snapshots the leaders, asks once per leader and publishes the actual loss from each quantity adjustment. `ContentMeasure` sums this invocation's outcomes across the choices and excludes an independent nested action. The rulebook still supplies the highest-life selection and the declaration of which losses count.

## Questions about live subjects and history

[Population questions](../../lua/standard/selection/questions.lua) reuse the world filter plan. An [authored condition](../../lua/standard/selection/criterion.lua) keeps its fact, period and polarity until a rule supplies the candidate. Named selections preserve these links for inspection. Rules use the existing history reader and its compact reductions when applicable. The [period](../../lua/standard/history/period.lua) can require a current opening to be newer than the last close.

The [question test](../../tests/features/selection/contract_questions.lua) checks a guard, lists, counts, role links, current control, the gap between periods, retirement and replay. [Trusted reads](../../lua/standard/history/subjects.lua) use retained event handles and the admitted subject type. The [nested and compact checks](../../tests/features/selection/contract_question_history.lua) show why a trusted lookup must reject unavailable detail even when a compiled rule can use a retained summary. No player access changes.

## Filter by declaration

The [classification declaration](../../lua/standard/authoring/classification.lua) preserves the parent, required predicate and excluded predicate on the owning symbol. [Qualification](../../lua/standard/rulebook/predicate.lua) supplies the subject and perspective to the same checks for concepts and named selections. The [five-role check](../../tests/features/selection/contract_classification.lua) follows one Combatant through inheritance, requirement, exclusion, an optional action parameter and an action binding. Inspect the named role before drawing conclusions from call dependencies.

[World filtering](../../lua/standard/selection/world.lua) uses live entities, the relation's indexed members, or the existing selector's query. The [three-player contract](../../tests/features/selection/contract_world_filter.lua) checks native list expressions against trusted session reads, including explicit source order, changed control, retirement and restore. Trusted reads can issue a native query per candidate and restriction. The game still owns disclosure. The evidence covers explicit roles and leaves inference from arbitrary callbacks open.

## Named declaration origins

[Named authoring](../../lua/standard/authoring/named.lua) anchors the verified input on its bound symbol. `Std.Symbols.origins(book)` reads those handles from the existing isolated assembly and returns a detached set of supplied option keys. This is setup evidence for trusted tools only. Native records, saves and player authority are unchanged. Constructors without this evidence cannot claim user authorship. The [terminal checks](../../../../inspector/tests/terminal.lua) distinguish an explicit value equal to a default, a different capacity and unresolved references.

[Participant rosters and Thing families](../../tests/features/authoring/catalog/contract_things.lua) keep their existing concept handles when used as a zone owner or member. The roster constructor supplies its emitted program names, including a custom list name. A Thing family supplies identity and the game supplies the instance predicate. Passing a second parent or input contract with the existing handle is rejected.

## Execution dependencies

The [Applicative Engine](../goal/README.md#applicative-engine-and-declarative-library) owns [execution paths](../../src/catalog/paths.hpp) in the admitted catalog. The [history planner](../../src/catalog/history/plan.cpp) follows enabled match roots and retains evidence for every registered route alternative. [Authoring checks](../../src/catalog/paths.cpp) start from all commands and interrupts and can narrow a literal key. Both follow replacement operations, reactions and nested calls. Lua supplies policy labels and warning text.

Previously, only the Lua checker followed rewritten work. The [replacement test](../../tests/features/history/retention/contract_rewrite_readers.lua) published one fact and observed zero after resolution in compact modes. Both rewrite forms now read one after restoration on either side of the edit. Replay reproduces the same bytes. Restricted roots still exclude the replacement. The [native test](../../tests/paths.c) checks literal keys, a missing route and an unused alternative after destroying the authoring catalog.

Each walk visits each reached definition once and examines its instructions and applicable route entries. Rank coverage compares each reached ranking query with the distinct operations that may be queued. The analysis includes conditional branches regardless of feasibility. A warning does not establish that any particular execution will take the path. Contradictory requirement warnings still use Lua source analysis.

### Synchronous call cycles

The [native cycle check](../../src/catalog/paths/cycles.cpp) takes call targets from the same admitted instructions. A direct call in a generated trial was rejected at composition while an equivalent literal route reached the runtime depth limit. [Action tests](../../tests/features/targets/contract_action_cycles.lua) cover the routed failure, a safe sibling, reactions, a live route change, preview, rollback, replay and a restored choice. A queued continuation can outlive the caller. Resolving it immediately can return to an active trial. [Native hosts](../../tests/paths.c) can apply the contract independently. [Ordinary query warnings](../../tests/features/authoring/analysis/contract_analysis_routes.lua) follow eager calls through literal routes and query rules. They leave conditional recursion available.

The standard builder still reports direct references early during library-free composition. The native check owns final admission, including the selected compact body. Each admission pass caches outgoing calls per definition and walks the reachable subset for each protected root. A computed key or pending resolution requires checking at most 48 active frames on entry. Re-entry is local to one execution. A suspended caller remains active on resumption. A separate interrupt has its own stack. The guard changes the catalog fingerprint only where runtime checks are needed.

### Compiled consequence discovery

A literal route used to advertise facts from every alternative. A reader could select an impossible consequence and always get zero. The [survey fixture](../../tests/features/outcomes/discovery/contract_compiled_consequences.lua) changes the route after installing a capture or measurement. Both checking and opening the edited game reject the old selection. Existing forks keep the original answer. The fixture also changes a compact body and removes a public quantity.

[Native discovery](../../src/catalog/paths/consequences.cpp) follows the same compiled inline targets as recursion analysis. It considers all registered targets for computed keys and excludes rollback-only trials. The [native host](../../tests/paths.c) can inspect private names after destroying the authoring handle. [Lua](../../lua/outcomes.lua) exposes facts with public fields. It checks the generated selection and projection at admission. Actual occurrence identity and order remain with the [runtime action window](../../src/runtime/events.cpp).

[Structural inspection](../../src/api/paths.cpp) follows that same walk across nested ownership boundaries. It preserves individual call sites, names the after rule and returns all structural targets to a trusted host. [Historical reads](../../lua/history.lua) use the same admitted program references. [Chess2](../../../../examples/chess2/tests/consequences.lua) checks regular and en passant captures, both possible rook sites, a quiet reply after a capture, foreign declarations and retained results. [Inspector](../../../../inspector/tests/chess2.lua) follows a declaration to its retained completion and back. The grid exposes transition fields only [by opt-in](../../tests/features/space/grid/contract_board.lua). A public field description grants no new player access.

Each native call scans each reached definition at most once and sorts distinct names. Lua counts and reads the result, sharing one answer per requested action during admission. No per-turn work or saved history is added. The [draft preview](../../lua/standard/consequences.lua) still works without a native library or complete book. It can only narrow route keys represented in the source operands. Computed branches describe possibilities. Arbitrary pending work selected by a resolver has no static producer claim.

## Read-only field queries

The [history planner](../../src/catalog/history/plan.cpp) recognizes a query that reads one field of its only reference argument. [Inspection](../../src/runtime/publication.cpp) still validates the live reference and charges the original execution budget. Reactions, scopes, history readers, measures and result dependencies keep the framed call. A reachable query cursor conservatively disables this optimization across the book. [The field query test](../../tests/features/history/retention/contract_field_query.lua) checks separate identities over the same field, rollback, historical values, an observing query, replay and restore.

## Authoring coverage

Read these alongside the [owner matrix](ownership-matrix.md). An exposed callable establishes reachability. The following checks ask which assembly decisions still escape to game code. Each row groups the related functions from the standard surface.

| Scope | Author supplies | Existing owner and derived evidence | Repeated work to remove or keep |
| --- | --- | --- | --- |
| Authoring | Named action, fields and uses | Parameter, Action and Catalog preserve scalar bounds and application sites | Derive the operation signature and forwarding. Keep opaque setup builders explicit. |
| Operations | Effect and result | Rulebook.action compiles requirements, admission and proposal | Replace manual parent command attribution and result locals for ordered uses. |
| State | Fields and rules of equivalence | Typed reads and conditions expose current values | Declare observations once. Do not infer equality from all fields. |
| Collections | Membership, identity and order | Existing list, lookup and membership operations | Derive grouping and comparison. Keep set versus multiset a game choice. |
| Space | Patterns and occupancy policy | Grid search compiles candidate queries | Reuse candidates in domain search. A candidate alone proves no legal move. |
| Turns | Players, endpoints, priority and reason | MatchResult stores checkpoint results | Share ordered outcome choice with games that derive their result on demand. |
| Time | Windows, scheduling and expiration | Clock and duration builders own transitions | Preserve lifecycle checks. A period is not an execution promise. |
| Choices | Ordered sources and dependencies | Target requests pack and discover values | Derive guards, proposals and bounded completion search from one input description. |
| Costs | Price, payer, timing and products | Payment and Declaration own reservations and receipts | Keep cost roles distinct from free inputs. Never charge during discovery. |
| Execution | Synchronous body or deferred policy | Decisions and permits test actual programs | Generate trials from the same body. Exclude command-only gates from underlying searches. |
| Intervention | When to amend, prevent or replace | Proposal records retain requested and applied values | Preserve distinct sibling sites. Zero applied and vetoed are different. |
| Consequences | Mandatory responses and their ordering | Settlement and watches already reconsider effects | Keep the existing settlement boundary in each trial. |
| Inspection | Audience, names, history interval and reset | History, Route and receipts expose authorized evidence | Derive visits and binding traversal. Host still owns presentation and disclosure. |

**Before and after.** Damage previously repeated the amount in the family, input assembly and forwarding builder. [Strike](../../tests/features/intervention/proposals/contract_damage_shield.lua) now supplies two fixed hits. One bound drives construction, original input checks and checks after Shield. Transfer previously offered tool 1 in the viewer and accepted tool 2 by direct command. [Transfer](../../../../tests/integration/transfer.lua) now explicitly limits crates to the loader. The route and command derive their respective offers and restrictions from that choice.

[Finite domain tests](../../tests/features/targets/contract_domains.lua) compare 144 partial execution questions with direct submissions across four option lists. They cover a fourth input, late refusal, an empty domain, an unvisited fault, a fixed fault, missing dependencies and static call cycles through generated queries or trial procedures. Computed dispatch uses the [active stack check](#synchronous-call-cycles). Unrestricted game procedures can still recurse. The compact-history [queue test](../../tests/features/history/contract_observation.lua) varies equality policy without changing the scan. The [outcome test](../../tests/features/match/contract_outcomes.lua) changes precedence while holding the state fixed at the decision. Chess2 checks both players, direct commands, proposed claims and restored outcomes.

**Remaining boundaries.** The convenience operation handles bounded integer uses and a single return. Domain traversal handles reference queries and finite integer alternatives. Timing, payment, mixed families, custom scalar observations and hidden information retain their existing explicit owners. A successful execution trial answers the underlying question only. The game must still identify command-only work, the observation boundary and which results may be disclosed.

## Testing a declared procedure

[permits](../../src/runtime/transaction.cpp) runs a synchronous procedure under the existing transaction boundary. Success and refusal both roll back. [The session test](../../tests/features/session/contract_permits.lua) compares writes, pending work, random draws and history with a control. A suspended choice or an exhausted budget fails the enclosing evaluation.

[Chess2](../../../../examples/chess2/tests/authority.lua) checks replies through the same board procedure as Move. A claim on a proposed move runs the actual command inside the trial and commits only the claim. The test bypasses the host and checks closed games again after restore and replay.

## Indexed grid candidates

For a material grid, [grid:candidateCells](../../lua/standard/space/patterns/candidates.lua) reads the existing cell and coordinate indexes for a set of declared patterns. It returns a sorted union of possible cells, including the source on a line. It grants no movement or visibility. The [grid test](../../tests/features/space/grid/contract_candidates.lua) covers rotated offsets, mixed axes and a member sharing coordinates. [Chess2](../../../../examples/chess2/tests/indexes.lua) compares narrowed moves and attacks with exhaustive queries. [Grid search](../../lua/standard/space/patterns/search.lua) derives those patterns from a composed command's initial guards or a boolean pair query. Grid constructors retain the geometry of their own predicates. A changed predicate loses that evidence. Conjunction can use any necessary bound. An unbounded alternative widens the union to every cell.

The [conveyor test](../../tests/features/space/grid/contract_grid_search.lua) checks an additional displacement inside a nested query, changed direction, replay, restore, reversed arguments, a redirect and a guard after a write. A trusted host can bind current source values. The [query form](../../lua/standard/space/patterns/search_query.lua) binds those expressions in the rulebook so both the host and authored rules can ask the same question. A search describes possible targets only. Final admission still belongs to the command.

## Grid departures

[LeaveGrid](../../lua/standard/space/movement.lua) ends membership through the grid transition that records departure. The [board test](../../tests/features/space/grid/contract_board.lua) checks live and retained occupancy, rejection of repeated removal and the absence of a destination. [Chess](../../../../examples/chess/rules/transfer.lua) releases the displaced unit before relocating the attacker. A direct write to a membership field does not publish a departure.

## Fixed grid lines

[CanAdvance](../../lua/standard/space/movement.lua) tests an offset against the declared cells and blocker. The [board test](../../tests/features/space/grid/contract_board.lua) moves a member and checks ordinary steps, strides and jumps. Only an explicit jump skips the interior. The caller supplies orientation and owns all consequences, including any separate capture rule.

The grid's `between(offset)` iterator shares the offset validator and visits lattice points strictly between the endpoints. The game decides what must hold at each point. The [line cases](../../tests/features/space/grid/contract_lines.lua) include reversed, vertical, indivisible and invalid displacements.

[Grid declarations](../../lua/standard/space/board.lua) compose fixed cells and optional moving members. The matcher uses the existing zone clearance query for members. The [board check](../../tests/features/space/grid/contract_board.lua) moves a blocker between rows, then verifies sight and entry through restore and replay. Fixed cells carry game-owned data. Their occupant transfers remain game policy.

Passing a definitions group to [MatchGrid](../../lua/standard/space/patterns/grid.lua) gives the grid ownership of the fixed coordinate fields and their [setup values](../../lua/standard/space/patterns/square.lua). The orthogonal and diagonal patterns use the existing line matcher. A game supplies the blocker predicate and decides whether a clear line permits movement, targeting or another action. Custom axes remain available through `grid:lines`.

The [scanner test](../../tests/features/space/grid/contract_lines.lua) changes a blocker on a 5 by 3 board and checks both patterns separately and together, including restore and replay. These indexes assume fixed coordinates. Moving the cells themselves would require updating their indexes.

## Game-scoped Things

[Named Things](../../lua/standard/authoring/models.lua) check a row or load a full batch through their declared parameters. Each model is data keyed within a Thing. `:load(rows)` registers templates. `:create()`, `:create(values)` and `:create(key)` request individual instances. `:createAll(rows)` registers and requests one copy of every row, or `:createAll()` uses already loaded rows. Each match allocates individual requests first, then batches in definition order and sorted model key order. [Creation](../../lua/standard/creation/catalog.lua) owns setup identity allocation, repeated copies and finalization. With no membership field it accepts only models without children and reserves no extra entity. [The existing child allocation checks](../../tests/features/state/creation/contract_creation_catalog.lua) exercise fixed-width membership. [The loaded model check](../../tests/features/authoring/catalog/contract_things.lua) follows two copies to one source, modifies one and verifies both through restoration and replay. This path covers setup, not spawning during play.

[Named Thing properties](../../lua/standard/authoring/properties.lua) use the same parameter checks for declaration and setup. The compiled contract links to integer fields and optional presence flags. Text and Action references are fixed setup records keyed by Concept ID and entity ID. The catalog checks each supplied Action against the installed program and records the reference. The [Thing tests](../../tests/features/authoring/catalog/contract_things.lua) cover omitted and zero values, foreign Actions and restored records. This covers instances built through `definitions:instance` and compiled with the catalog. It imposes no gameplay rule for invoking the Action or modifying the number.

[Thing](../../lua/standard/authoring/thing.lua) binds named data through the Concept constructor. The game catalog publishes every definition when the rulebook links, including unused ones. Setup owns instance creation. The [contract test](../../tests/features/authoring/catalog/contract_things.lua) checks forward references, invalid batches, variants, cross-game identity and the number of runtime entities. A game persisting numeric codes must preserve its ordering across compatible releases.

## Standard library names

The [surface directory](../../lua/standard/authoring/surface.lua) follows the same callable paths, scope order and parameter inspection as the API reference. [Named constructors](../../lua/standard/authoring/named.lua) identify their provider and expose the roles actually emitted by each Zone and participant roster. A generated fact can have a definition without a declaration ID. A model collection comes from the same address used to publish initial instances. These are detached setup descriptions. The native session remains the authority for values and history.

[Inspector coverage](../../../../inspector/tests/standard.lua) exercises lookup, both directions of the provider link, an empty and a populated collection, initial model and instance links, and occurrence history after restore and replay. This does not claim that every arbitrary use of a standard function in Lua has a recorded provider. The catalog must supply that link before a consumer can show it.

The [export check](../../tests/features/authoring/catalog/contract_standard.lua) compares each direct and scoped name with the original function. The [grid case](../../tests/features/space/grid/contract_direct.lua) uses that path for legal destinations, rejected and accepted commands, retained movement evidence and replay. The inventory counts each original path once. A new spelling adds no runtime owner.

## Conditional facts

The operation owns execution. A rule owns its predicate, field selection and emitted fact declaration. The [entry rule test](../../tests/features/authoring/actions/contract_entry_rules.lua) checks the actual application across rejection, repeated compilation, restore and replay. [Chess](../../../../examples/chess/rules/capture.lua) uses the same mechanism for ordinary and off-destination displacement. The [Inspector check](../../../../inspector/tests/outcomes.lua) follows the transfer and the earlier movement independently. Coverage is limited to ordinary single-body operations and direct argument or field projections.

## Packet identity

**18 December 2026** · [Public contract](../../docs/symbols.md#packet-identity) · [Native ownership](../../src/runtime/context.cpp) · [Checked statement groups](../../lua/authoring/packets.lua)

Two equal Carry applications previously yielded distinct call sites only when delegated. Inline writes exposed the command alone. Repeating a two-call use twice gave four call openings with the same site. There was no handle for either pair.

The compiler uses the existing application lookup for both diagnostics and statement attribution. A linked opening remains the identity of a single direct use. Checked groups without a shared opening use one parent row in the existing journal. The frame already retains its current parent across suspension. Result indexing and rollback both skip packet markers when identifying the actual caller. The native lookup supplies both rule and trusted host answers.

[Application tests](../../tests/features/authoring/actions/contract_packets.lua) distinguish skipped, inline and delegated sites, repeated pairs in a loop and adjacent repeats, refusal, veto, suspension, interrupt, restore and replay. [Membership tests](../../tests/features/history/causes/contract_packet_membership.lua) keep an inner contribution separate from its caller, expose the correct enclosing application, preserve lexical locals and direct results, and exclude reactive work. No game-specific handler or independent packet registry was introduced.

The program fingerprint includes the new instructions. A previously saved book whose compiled body changes needs migration or refusal. The checkpoint layout stays the same. Journal positions and event serials can change across different builds.

The deferred probe originally recovered both work handles and zero packet openings. [A paid declaration](../../tests/features/timing/execution/contract_deferred_packets.lua) now keeps its request through targeting, deferred execution, nested chains and suspension. Its copy settles independently in either order. The tests cover cancellation, refusal, replay, restore and restricted evidence for two viewers. [A nested fee](../../tests/features/payment/consent/declaration_methods.lua) retains its own receipt outside the request packet.

[Checked queue sites](../../tests/features/queue/control/contract_queue_packets.lua) cover skips, repeats, handoff and two work items issued together. [Nested settlement](../../tests/features/history/causes/work_scope.lua) separates the work being scheduled from the work currently running. A single native traversal answers scope, resolution and packet queries with different stopping conditions. Only packet membership follows the removal back to its queue opening. The declaration's existing push is still the exact work-to-commitment link. No lookup by packet can substitute for that link.

[Repeated declarations](../../tests/features/timing/execution/contract_repeated_declarations.lua) exposed two competing answers. A definition-wide flag collapsed repeated requests into one invocation. Raw host searches ignored amendments to the work query. An executed group now supplies the request before charging, and inspection follows the declared queries. Direct callers and action outcomes keep their own boundaries.

The [author walk](../../lua/authoring/instructions.lua) supplies each executable sequence to grouping. A second list of supported blocks had lost inline writes under `collect_events`. [Compiler checks](../../tests/features/authoring/actions/contract_packets.lua) compare the same step inline and delegated and reject handwritten delimiters and copied call links. The native API accepts trusted compiled instructions. Typed application proofs belong to the Lua publication boundary.

[Discard](../../tests/features/payment/costs/contract_discard_roles.lua) previously identified the cost only on its payment line. The debit operation and line now share the checked cost opening. Its later use as an effect retains a different result and role. This uses the same operation, action outcome and receipt mechanisms. Standalone fragments without a published catalog have no attributed site.

[Viewer traversal](../../tests/features/history/causes/contract_packet_membership.lua) selects only projected rows with an explicitly authorized packet link. A nested member can appear in a wider traversal without appearing in the direct list. The external Quali composition's `tests/discard_roles.lua` checks two actual cards, a suspended choice, one debit and both retained outcomes.

**Open** · Arbitrary splits across programs without an explicit relationship remain outside this guarantee.

## What does an action declare and what did an application use?

[Declared roles](../../tests/features/authoring/actions/contract_declared_roles.lua) distinguish setup limits, executable costs, guards, contributions and results. The family owns the normalized checks. The enclosing declaration retains the configured limit. Each use retains its bound operands and read locations through restore and replay. Missing outputs, undeclared fields and a non-guard requirement fail at construction or expansion. Actual public facts still belong to the completed invocation. Strata cannot infer the business meaning of an opaque Lua function.

## Do partial choices and completed proposals agree?

[Target discovery](../../tests/features/player/decisions/contract_proposal_tree.lua) compares the same ordered inputs through lazy expansion and complete enumeration. Both preserve dependent choices and discard a dead end. A deferred declaration still uses its admission query. A complete proposal goes to the viewer for command probing.

## Can a viewer recover only its published evidence?

[Authorized ancestry](../../tests/features/history/causes/contract_public_causes.lua) links repeated equal effects to their own invocation and originating fact. An earlier cause remains identifiable after answering a prompt. A second viewer receives no links, and replay allocates fresh references. The game decides which relationships may be disclosed. The selector can answer only from retained, presented evidence.

[Player surfaces](../../tests/features/player/decisions/contract_player_surface.lua) exercise `S.Route` and `S.View` through a Strata endpoint alone. A rejected proposal disappears before selection. Two equal occurrences remain distinct within the accepted revision. A second viewer reading replay sees public history and no private rows. The game supplies the disclosure policy and the caller must select the correct viewer’s published state.

## Can a rejected action family be retried?

[Typed applications](../../tests/features/authoring/actions/contract_action_family.lua) check direct binding against the same inherited integer limits and scalar alternatives as construction and admission. A failure in the second build, assembly, verification or lowering leaves earlier roles and reverse references intact. Retry uses the original scope. The transaction covers Strata registration and linking. Arbitrary changes a callback makes outside that work remain with its author.

[Attack and Shield](../../tests/features/intervention/proposals/contract_damage_shield.lua) follow an individual Damage application through amendment, completion, restore and replay. The example covers one target and one optional intervention. The game still supplies the rule body and its invocation.

## Can a builder discard a named input?

[Application fields](../../lua/standard/symbols/fields.lua) use the owner's declaration edges to require an instruction for each nominal reference under a checked application. Strata requests this for composed actions, including those authored through QNTK. [Repeated restrictions](../../../../tests/integration/restrictions.lua) exercise omission, foreign owners, changed guards, parent assembly and a skipped branch. Live, restored and replayed sessions identify the surviving application and the individual declaration references.

A separate [compact program](../../tests/features/authoring/composition/contract_application_fields.lua) previously dropped the only guard. Inspection rejected actor 2 while replay admitted the same actor. The ordered compiler walk now checks both bodies for the named links. This verifies presence in executable code. The game must still establish reachability and correctness of a custom predicate. Plain configuration data and arithmetic can still disappear inside an arbitrary Lua callback.

## Does a snapshot change a normalized input?

[Producer verification](../../tests/features/authoring/composition/contract_expansion_snapshots.lua) follows an opt-in expansion through detached declaration copies. The same check rejects a changed nested value and an unrelated producer. Ordinary expansion guards remain local. The weak setup association never enters a match. [QNTK's application check](../../../../tests/integration/applications.lua) exercises conversion once, two identical sites, one skipped instruction, and retained operand evidence. Checked applications with executable output now require scalar reads. The [adjusted charge](../../../../tests/integration/applications.lua) retains a declared 7 and a charged 3. A bare literal or a bound read in an unused output fails. Plain data calculations remain available. Named references in checked applications follow the field checks above.

## Does the rule observe the published fact?

[Rule observation](../../tests/features/timing/reactions/contract_rule_observation.lua) changes a rule's native target while leaving the original fact handle intact. Assembly and admission both reject the disagreement. The compiled rule must also match its indexed phase, target and observation edge, even if a manually changed reverse edge agrees with the forward one. A valid observer fires only on the declared fact. Both the observation and the result survive restore and replay. A bare name without a catalog has no separate recorded declaration to compare.

## Which operation replaces queued work?

[Rewrite ownership](../../tests/features/queue/programs/contract_rewrite_owners.lua) checks both operands of a queue rewrite, by position and by work identity. It rejects same-named replacements and sources, including after scope lowering. The declared replacement can supply its own procedure. The test restores the modified queue before execution, then checks the operation and receipt after replay. Named historical reads and queue edits appear as users of the declared operation. Identically spelled parameters and fields remain separate.

## What happens when a finished book gains another rule?

[Catalog coverage](../../tests/features/authoring/catalog/contract_catalog_integrity.lua) checks the exported owner count, named programs, generated owners and every explicitly owned definition in a finished book. A vocabulary-only export remains available. A marked application cannot claim an unindexed call. [Extension tests](../../tests/features/authoring/catalog/contract_catalog_extensions.lua) compare independent grants, an empty book gaining its first query, a published presence predicate and both redirect rules. The compiler retains an isolated authored graph during setup and regenerates program uses after these changes. An extension requires the Lua book. Detached records support inspection.

[Catalog cost probe](../../tools/audit/ownership_catalog.lua) builds 64, 513, 2,048 and 4,096 different commands emitting one shared fact. It extends a permission, opens the book and checks the final reverse page, the full list and the executed fact. At 4,096 uses the median of three local LuaJIT runs was 22.66 ms for setup, 27.86 ms to extend, 293.95 ms to open, 0.672 ms for the final page and 4.186 ms for all users. These are process CPU times on this workload. Reindexing traverses the book and retaining the setup graph costs memory. Repeated extensions and deeply nested applications still need measurement.

## Do settlement and delivery observe the same signal?

[A typed group](../../tests/features/timing/reactions/contract_signal_owners.lua) publishes a mark and an unrelated final sibling. The scheduler captures the mark, waits for mandatory repair, then delivers once. Both rules appear as users of the original mark. A separate earned fact has a retained lapse disposition. Restore and replay preserve those answers. A reference to another declaration with the same name is rejected at grouping or admission. This preserves explicit subscriptions. It does not infer which initial events matter to the game.

## Can an unrelated procedure collect the price?

[Payment ownership](../../tests/features/payment/costs/contract_payment_owner.lua) substitutes an identically named procedure that debits another balance. Raw admission rejects both a foreign handle and a missing owner. Editing the original options after declaration cannot redirect the supplier or balance. The valid operation agrees with its receipt and balance change through restore and replay. A game can still choose an untyped instrument or supply custom logic that fails its own economic intent.

## Does a direct plan enforce the same selector as linking?

[Target admission](../../tests/features/authoring/catalog/contract_binding_errors.lua) passes a same-named foreign selector through a direct plan and a restricted catalog with its selector list omitted or replaced. Both paths check the registered handle, the binding result and the allowed fields. Unrestricted standalone plans may still supply a local selector. [Conditional access](../../tests/features/targets/bindings/contract_target_policy.lua) exercises a linked refinement through live validation.

## Can an author change an already declared contract by accident?

An unsupported third argument to `a.when` could lose a fallback permission check before linking. The [constructor](../../lua/author.lua) now rejects it at the caller. [Direct checks](../../tests/features/authoring/inputs/contract_author_inputs.lua) cover multiple Lua returns, explicit nil, a false predicate and an empty branch. [Builder admission](../../tests/features/authoring/inputs/admission_lists.lua) reports the discarded-branch attempt as `compile.authoring`.

The [argument check](../../lua/authoring/arguments.lua) reads a fixed function's signature when the module exports it. The [API map](../../tools/api_map/exports.lua) follows the same declaration through adapters. A generated invoker obtains its limit from the installed signature's parameter parser. Variable-length inputs preserve the supplied count through the existing dense sequence check. [The audit](../../tests/features/authoring/inputs/contract_author_arguments.lua) walks the author, standard, definition, rulebook and content exports. It also exercises generated calls, scopes and game-defined methods. A valid false input survives execution, restore and replay.

[Decision checks](../../lua/standard/rulebook/decision.lua) normalize both spellings of a requirement before selecting a single source. An unknown key on a positional requirement and a bound predicate overriding an explicit false used to pass. The signature check alone cannot infer required inputs, allowed keys inside arbitrary option tables, or which arguments a custom variadic builder reads. Those remain responsibilities of their definitions. The export audit covers the public module tables and selected generated functions.

[Structured declarations](../../tests/features/authoring/composition/contract_declaration_data.lua) preserve nested symbol and binding handles while isolating changes to inputs, literal schemas and attributes. The linked input and its reverse use survive restoration. [Application admission](../../tests/features/authoring/catalog/contract_catalog_integrity.lua) rejects missing, extra and mistyped values and malformed expression records. Only the expression operation is recorded. This cannot prove that a well-typed value or an operation label agrees with a separately edited program. Lua functions can still close over mutable state.

## Is the resumed queue still the declared work?

[Queue restoration](../../tests/checkpoint/work.hpp) applies the journal’s edits to pending openings during the existing restore walk. It checks the current operation, bound arguments, controller and lifetime link against each queued item. The same replacement signature check governs compilation and restore. Inherited links are now explicit on copy openings. A resolving frame inherits the recorded controller while the calling command retains the actor. The tests change one value at a time in all three history modes and exercise both stream and buffer reads. Scratch space grows with peak pending work. This cannot establish that every authorized edit was desirable under a particular game’s policy.

## What grants permission to retract a command?

The [correction registrar](../../src/api/takeback.cpp) compiles one frozen scope and publishes that row for inspection. The instruction compiler checks its use. History planning and replay consume the same admitted scope. [Native admission](../../tests/admission.c) checks a publication collision and retry. [Scope checks](../../tests/features/authoring/catalog/contract_scope.lua) show that copying the row into metadata grants no authority and that inspecting a restored session returns detached data.

## Can replay quietly produce a different game?

The [catalog identity test](../../tests/checkpoint/catalog.hpp) opens a game whose encoded instructions exceed 64 MiB, restores and replays its small save, then changes only the last guard label. The other catalog refuses the save. Fingerprinting and replay share the [checkpoint writer](../../src/session/codec.hpp) in checksum mode. Tests compare its result with a single contiguous digest across full blocks and a partial final block.

[Replay integrity](../../tests/checkpoint/replay.hpp) changes the random state, queue authority, watermark and suspended operand stack on separate branches without touching their inputs. Full replay refuses each divergent branch. A restore also checks the retained input against the actor, operation and arguments that started each revision. A retired period can move the physical position of an answered request. The request must remain within its recorded position bounds, and full replay checks the resulting state. An intentional omitted input still uses [survivor validation](../../tests/features/history/corrections/contract_replay.lua). The checkpoint checksum detects accidental disagreement in trusted data. It supplies no authentication or proof against deliberate collisions.

## Who can answer after restore?

[Request restoration](../../tests/checkpoint/requests.hpp) rebuilds the open question stack from recorded requests, transfers and answers. A resumed execution must match the recorded initiator, parent and final chooser. Completed answers must belong to the corresponding offer. A historical answer can reference a subject that later retired. Tests use checksummed drafts, both transfer APIs, compact and inspection histories, a nested interrupt, and a declined attempt to answer by the former chooser. This verifies consistency within a trusted save. It does not authenticate who submitted an input.

## Which evidence survives a denial?

[Attempt diagnostics](../../tests/features/session/contract_attempt_reports.lua) cover a caught denial that allocated a temporary chooser, filled the diagnostic ring and then reused the identity in the caller. The outer command retains the denial and its own reports. Both probing and submission discard reports issued inside the rolled-back attempt. Successful attempts and uncaught failures retain their diagnostics. The ring still bounds evidence to eight reports.

## Can the compiled description contradict itself?

Both indexes can agree with each other and disagree with the author. [Admission and reindexing](../../lua/symbol/assembly.lua) now consult the same retained graph for a finished book. The [negative controls](../../tests/features/authoring/catalog/contract_catalog_integrity.lua) replace 2 with 9, change a binding's type and read location, alter an expression contract, detach a child and move both directions of a receipt link to the parent. Every edit preserves a plausible description. Each fails before play. Generated programs can still append links.

The [grouped fact test](../../tests/features/authoring/composition/contract_fact_applications.lua) also redirects a compiled instruction to an existing use of the same fact in the same program. Admission checks the argument path recorded at lowering against the indexed use. The retained graph covers authored declarations and links. It does not prove that arbitrary transformed instructions are equivalent to the source or that every generated edge has an authored equivalent.

[Catalog integrity](../../tests/features/authoring/catalog/contract_catalog_integrity.lua) deliberately breaks one side of a link without touching executable behavior. Both checking and opening now reject missing and repeated reverse edges, mismatched roles, invalid application definitions, cyclic parents and conflicting program owners. A reverse user carries the forward use index, so a tool can follow repeated uses without guessing by name. [Admission](../../lua/symbol/links.lua) walks the catalog once per setup with temporary space proportional to its edges. This checks structural agreement. It cannot establish the intended meaning of a consistently misdeclared rule or recover a declaration that a game never supplied.

## Can a valid program execute the wrong application?

The [two charges](../../tests/features/authoring/composition/contract_execution_fidelity.lua) use the same command, debit, payer, amount and role. The first branch is skipped. An ordinal swap conflicted with its linked argument, but swapping both entire references used to credit the skipped charge. [Grouped facts](../../tests/features/authoring/composition/contract_fact_applications.lua) exercise the same failure across emission and publication. Both admission paths now reject the swaps. Restore and replay preserve the second charge and its effect on the intended payer.

The [application binder](../../lua/standard/symbols/applications.lua) resolves a scalar from the closest owned output. The same bound quantity can feed multiple operations, as in Quali Drain (`quali-on-strata/tests/release/instances.lua`). A direct call must retain that source operand through input adjustment. [Constants](../../tests/features/authoring/inputs/contract_executable_inputs.lua) keep their nominal source through final lowering.

Selecting only marked calls and their enclosing branches missed two changes. Enabling the first charge through an earlier local assignment left 4 instead of 7. Editing the debit procedure left 1 while its receipt still said 3. A [routed payment](../../tests/features/timing/execution/contract_execution_routes.lua) produced the same mismatch when only the dispatch destination changed.

The [assembly](../../lua/symbol/assembly.lua) now retains [ordered instructions](../../lua/symbol/executable.lua) from the compiler walk for each published program, including unowned helpers, listeners and alternate compact history bodies. The same check protects signatures, nominal operands, application links, relative listener order and existing dispatch destinations. Only the assembly uses the compact operand codes. Native execution and history keep their existing formats.

Composition checks published inputs before late dependency resolution. A proposal insertion reuses the [expansion check](../../lua/standard/symbols/expansions.lua) to reconstruct the output from its source and detached arguments. The source must lead back to the published instructions. The tests change an effect before insertion, restore it afterwards, and change a new guard after composition. Both Quali loaders can still install a second intervention (`tests/features/quali_publication.lua`).

The boundary starts at publication. It cannot detect meaning omitted before linking or establish that a game chose the right algorithm. Plain fragments and newly appended unowned test helpers can still run without catalog attribution. Use composition to publish extensions. Initial field values and other match setup remain separate inputs.

## Which application actually ran?

[Expansion checks](../../tests/features/authoring/composition/contract_expansions.lua) compare the producer's original contribution with the one presented for linking. Quali's chain tests (`quali-on-strata/tests/release/chain_integrity.lua`) change a declared amount, exchange same-shaped chains, edit a nested effect, relabel the template and remove application evidence after printing. All fail setup. A stack modifier (`quali-on-strata/tests/release/applications.lua`) moves the printed strike into a conditional branch. Only the original branch retains its application. An incorrect builder can still generate consistently incorrect output.

The [implementation guide](../goal/implementation-guide.md) requires separate identities for a shared definition, its local applications and each invocation. The [catalog](../../lua/standard/symbols/applications.lua) owns local sites and explicitly assigned outputs. Both directions of a link retain the application and role. The direct call instruction carries the exact reference index. A retained opening and completion resolve it against the calling declaration. [Independent transfer checks](../../tests/features/authoring/composition/contract_applications.lua) skip an identical first use and verify the second across fork, restore and replay. The [C contract](../../tests/contract.c) checks a marked action and an unmarked caller.

[Direct and grouped facts](../../tests/features/authoring/composition/contract_fact_applications.lua) preserve distinct sites for identical payloads. The test skips the first use and leaves an unmarked emission unattributed across fork, restore and replay. A transient publisher has no retained opening to resolve.

Quali (`quali-on-strata/tests/release/applications.lua`) checks the released Scorpion and Millipede. Repeated strikes (`quali-on-strata/tests/release/instances.lua`) separate their inputs, effects and actual calls. The two-copy test (`quali-on-strata/tests/release/symbols.lua`) follows a restored hit through DamageTarget to Attack. These claims cover trusted inspection. They do not establish player disclosure, identification after retirement, provenance through indirect dispatch or full description of every rulebook input. Investigate the cost of reading large owner records repeatedly.

[Conditional refinements](../../tests/features/targets/bindings/contract_target_policy.lua) keep the declared filter, its policy and its two registered alternatives separate. A spent pass remains available on admitted work. A closed room still fails. Quali modifiers (`quali-on-strata/tests/release/modifiers.lua`) check Imbue, round expiry, one-use addition, selective removal, clearing, Spectral restrictions and retained evidence. The ability preview and work inspection expose modifier identities. They do not yet explain every individual grant source to a player.

[Book isolation](../../tests/features/authoring/catalog/contract_catalog_books.lua) compiles two callers from one vocabulary with a failed link in between. Each finished catalog has its own forward uses, reverse pages, application values and program identities. Editing an exported row cannot change the next compilation. The extra copy is paid during assembly. Admission checks the resulting links. Independent editing of the executable and its literals can still change their meaning.

[Catalog retry](../../tests/features/authoring/catalog/contract_catalog_retry.lua) checks that failed declarations publish no child definitions, reverse uses or selectors. [Native setup](../../tests/catalog.c) rejects a malformed Takeback without changing compatibility with the earlier save. These are declaration-level guarantees. A sequence of separate declarations is still a sequence of separate admissions.

## What changes when an indexed member retires?

[Provider retirement](../../tests/features/settlement/contract_settlement_liveness.lua) changes a liveness predicate through the consumer's reference or stored identity. The test separates a departure during the wave from a departure just before it. Two consumers enter the next wave. The same lookup succeeds with 65,539 initial entities, beyond a single native list. A shared provider with no path from the subject still requires an explicit mapping.

[Retirement during settlement](../../tests/features/settlement/contract_settlement_retirement.lua) removes a member after reassignment and during a later wave. The previous station must be reconsidered even if the worker made no field writes. The check covers direct and composed lookups, stable unrelated vacancies, rollback, save and replay. [Change derivation](../../lua/standard/settlement/dependencies.lua) shares [indexed lifecycle changes](../../tests/features/state/membership/contract_lifecycle_changes.lua) across inverse reads. The test settles 65,537 live entities with only the affected identities in the change lists. [Creation at defaults](../../tests/features/settlement/contract_settlement_creation.lua) uses the same journal index to find arrivals. It checks two indexes, an assignment overridden within the wave, and creation followed by retirement. An initial event still needs an explicit subscription.

## Which parts of an ability belong to Strata?

[Assembly](../../tests/features/authoring/composition/declaration_assembly.lua) checks a shared query provider, a hidden command, a priority stack and a draining queue. The same declared operation supplies the player choice, admission, execution and retained explanation. A player sees only actions the host published. The trusted host follows the commitment and work through a restore. An unused provider stays dormant. A missing promised query fails during compilation.

[Declaration methods](../../lua/standard/declaration/methods.lua) require a common work signature. The payment owner computes the last product pool against existing reservations in one call. [Pricing](../../lua/standard/payment/pricing/bill.lua) and the host quote share the quantity rule and modifier layers. A quote grants no authority. The game (`games/quali/book/README.md`) still chooses source visibility, prerequisites, payment order, and whether a visit survives a change of location.

## Whose fragment actually executed?

[Program adapters](../../tests/features/queue/programs/contract_program_owners.lua) reject a same-name substitution of a declared base or appended effect. A template can be installed under two owners without acquiring either identity. The same appended fragment executes twice with separate invocations of its named helper. Quali edits (`tests/support/book/programs.lua`) identify Extra after an append or replacement and on replay. This identifies the executable fragment. Distinguishing which edit supplied each of two identical entries still needs evidence from the edit history.

## Which charges compete for one balance?

The [account binder](../../lua/standard/payment/costs/account.lua) pairs the declared storage identity with a live account reference. Each term supplies its own adjusted amount and capacity. [Shared storage](../../tests/features/payment/accounts/contract_shared_storage.lua) tests direct costs, separate queries over one field, capped formulas and independent holders. The [sponsor checks](../../tests/features/payment/accounts/contract_accounts.lua) distinguish the account from the supplier retained on the receipt. A game must designate the pool for a computed formula that shares storage.

## Which charge did the payer settle?

[Two methods](../../tests/features/payment/costs/contract_cost_applications.lua) share a debit operation and equal amounts. Pricing changes settlement order and waives one charge. The paid line and the zero adjustment each resolve to their own cost and method. A different declaration with the same name cannot replace the linked cost. [Selected methods](../../tests/support/cost_command.lua) and Quali resolution (`tests/support/book/resolution_payment.lua`) follow actual offers. [Target prices](../../tests/features/targets/assignment/contract_target_bills.lua) retain their field link. Explicit low-level plans, added costs and discarded publishers supply no printed application. A changed trigger or supplier still needs its own behavioral test.

## Which candidates belong to a combined filter?

[Target linking](../../lua/standard/targets.lua) records the printed selector at the declaration site and links any conditional policy to the same application. Its registered parent chain supplies the original restrictions. Bite and Fortification (`quali-on-strata/tests/release/evidence.lua`) check the offered pool, projected decision, submission, unchanged state on rejection and reverse lookup after replay. Quali owns the attack profile. Strata checks the [derivation](../../tests/features/targets/bindings/contract_target_refinement.lua). A custom selector still needs an explicit game policy to participate in a profile.

[Selection](../../lua/standard/selection/filter.lua) checks branch result types and anchors, preserves first encounter order and applies shared constraints. A game specifies the sources. The [contract](../../tests/features/selection/contract_filters.lua) checks the query, membership test and retained branch references. Membership cost still depends on the component queries. [Constraint inspection](../../lua/standard/selection/constraints.lua) records the presence of an inline predicate and keeps named dependencies addressable. [Temporal checks](../../tests/features/history/projection/contract_temporal.lua) exercise both the live condition and the recorded relationship after a team change.

## Who owns a delegated selection?

[Selection](../../lua/standard/selection/prompts.lua) accepts the intended chooser on a pick from a captured list. The game supplies the list and player. Strata checks participant eligibility and answer authority, preserves the waiting request and honors the visibility policy. [Contract tests](../../tests/features/selection/contract_selection_policy.lua) exercise the same list across competing responses and a fork.

For [named alternatives](../../tests/features/player/prompts/contract_options.lua), the request’s enclosing procedure identifies the selection record. A plain numeric prompt from another command keeps its own name even when the name, chooser and limits match a menu after restore.

## Which answers must agree across a target declaration?

[Target populations](../../lua/standard/targets/pool.lua) derive ordered offers, single-item checks and work revalidation from the same selector. An extra acceptance predicate restricts both paths. [Pending job tests](../../tests/features/queue/selection/contract_pending_filters.lua) follow a controller change through source discovery and occurrence admission. [Chained targets](../../tests/features/targets/assignment/contract_target_paths.lua) compare the first choices and availability with 4,096 independently enumerated pool combinations, including duplicate identities and reuse of a nonadjacent selection.

[Proposal requirements](../../lua/standard/targets/requirements.lua) distinguish prerequisites from rules that require the chosen arguments. Complete-proposal checks use the canonical decision, including redirects. [The action test](../../tests/features/targets/assignment/contract_target_admission.lua) compares choice lists, batched and individual probes, actual receipts, invalidation after queuing and the effect of changing an unrelated unit. The eligibility of an already paid action is determined by its live target contract. Its price belongs to admission.

[Joined dependencies](../../lua/standard/targets/dependencies.lua) keep every earlier binding required by a later anchor and exclusion together. Previously a paid request could start with no complete assignment. [Ticket checks](../../tests/features/targets/assignment/contract_target_joint.lua) compare 256 pairs of pools against independent enumeration, including the balance, outcome and receipt count. The search can grow with the number of mutually dependent candidates. Unrelated components are checked separately.

The plain population path handles a 5,000-entity selection in a local check. Repeating full admission for every item exhausted the default execution budget in the same fixture. Rules needing a complete proposal can still require that work. Earlier inputs do not imply a solver for arbitrary combinations of future conditions.

## What does a shared owner authorize?

A program name identifies what runs. A declaration identifies who owns the program. The same Action can own its procedure, eligibility query and several private checks. Following a query's owner to explain a decision is valid. Replacing the query with that owner's procedure would turn a read into an effect.

| Question | Canonical answer | Evidence and boundary |
| --- | --- | --- |
| How does a record retain a declaration? | [Record encoding](../../lua/records.lua) stores a nested declaration’s qualified ID. The root remains plain data. Unresolved input bindings and disguised tables are rejected. | [Record checks](../../tests/features/authoring/catalog/records.lua) distinguish an Action and a Concept with the same name on read, fork and restore. An ID alone grants no execution or viewer authority. |
| Which program can run? | [Public calls](../../lua/standard/content.lua) retain the installed declaration. [Outcome lookup](../../lua/standard/consequences.lua) checks identity and resolves the exact requested program before inspecting scope and publication. | [Action identity](../../tests/features/authoring/actions/contract_action_identity.lua) rejects private checks, decisions and foreign namesakes. Plain string calls intentionally select by name. A separately assembled fragment can defer a missing definition to final linking. The same substitution checks apply before and after lowering, including a query nested inside a publication. |
| Which command or query may a host bind? | [Admitted signatures](../../lua/inputs.lua) validate declaration identity before reducing a handle to a name. [Viewer candidates](../../lua/viewer_input.lua) and [query projections](../../lua/visible_references.lua) use that same lookup. | [Player authority](../../tests/features/player/decisions/contract_player_authority.lua) rejects foreign projections and routes before they can publish a result. A player can still act only through the references and decisions released by the endpoint. |
| What does an included check require? | [Decision composition](../../lua/standard/rulebook/decision.lua) binds the original predicate, refusal and input constraints to the supplied arguments. [Public descriptions](../../lua/standard/authoring/vocabulary/requirements.lua) expose only recognizable public constraints. | [Attachment admission](../../tests/features/state/attachments/contract_attachment_admission.lua) follows a part through inspection, refusal, placement and restoration. A computed owner has no direct input name. A transfer releasing a competing claim still needs its own batch admission policy. |

These are setup-time checks. They do not broaden player visibility or add a second runtime evaluator. A useful next challenge is to trace how a composed decision explains a derived input to an authorized caller without disclosing private state.

## From declaration to player decision

The host used to reject `{cost=3}` for a command declared with `cost:int`. A list query also required its caller to choose a different method. The [signature reader](../../lua/inputs.lua) now supplies both argument order and result shape from the admitted declarations. The [player adapter](../../lua/player.lua) binds published rows to one revision. The viewer still owns reference translation, visibility and receipt validation. The [decision test](../../tests/features/player/decisions/player_decisions.lua) exercises both directions, including a private offer, a stale page, a retry, a decline, a large range and a resumed branch.

## Historical evidence and branch storage

[Measured results](history.md) cover the original full journal, compiler-selected evidence and a period policy. Catalog admission owns the reachable program set, reader inventory, aggregate slots and lifetime conflicts. The game declares boundaries and host needs. Runtime frames deliver reactions even when no trace is requested. Event serials preserve order independently of physical row positions. Only settlement can retire payloads. The [reduction tests](../../tests/features/history/retention/history_planner.lua) cover current and previous periods, a saved decision and an escaped reference. The [root tests](../../tests/features/history/retention/history_roots.lua) require dynamic alternatives to stay available and excluded host requests to fail.

The journal, input and list archives own shared pages. Forks retain separate live indexes. Aggregate updates participate in transaction rollback. Checkpoints bind to the frozen policy, and replay verifies the resulting journal. Host reads of omitted records fail explicitly. The measured storage improvement covers two matches. Long-lived indexes, arbitrary lists and unbounded readers still need independent budgets.

The [storage comparison](storage.md) separates the compiler's historical and changed-field readers, the journal's evidence of writes and the collection store's identity and payload ownership. A [resumption test](../../tests/features/state/indexes/retained_storage.lua) protects a list through a command and a later after-rule decision. A [checkpoint test](../../tests/checkpoint/packed.hpp) covers migration and damaged references. Field index hints can change across restoration. The collection lifetime is part of the saved contract.

The [trusted history adapter](../../lua/history.lua) resolves stable events, named inputs and collection contents. The runtime adds a branch-local field index on the first historical host read when compiled rules have no such reader. Compact sessions release unpublished temporaries automatically. The [named history test](../../tests/features/history/projection/named_history_reads.lua) checks retirement, fork, restore, replay and legacy policy matching.

[Proposal evidence](../../tests/features/history/causes/contract_provenance.lua) follows the request, amendment, admission, interruption, changes, publication and completion through the same journal. [Failures](../../tests/features/intervention/proposals/contract_proposal_failure.lua) distinguish refusal before admission, veto, partial application and rollback. [Recovery](../../tests/checkpoint/provenance.hpp) checks the saved invocation against its retained arguments and program boundary before a suspended frame can run. These structural checks do not independently execute the game's predicates.

[Consequence ownership](../../tests/features/outcomes/discovery/contract_consequence_origin.lua) follows inline reactions through helper and fact declarations. The native action window selects occurrences for measurement, captures, permission charges and trusted host reads. Full explanations walk the invocation and detach its retained changes. Use the indexed outcome query for a named projection.

## Scope and confidence

The [matrix](ownership-matrix.md) assigns the implementation files under `src`, `include` and `lua` and the catalogued callable entries to 53 review responsibilities. These cover declarations and authoring, state and execution, relationships and space, time and interaction, costs, interventions and settlement. Each row identifies a contract, witnesses, limits and the next challenge.

| Result across 53 × 12 questions | Count | Interpretation |
| --- | ---: | --- |
| Direct | 451 | A contract exists at the scope in the row. Combinations can still fail. |
| Bounded | 161 | Check audience, supported inputs, lifetime, composition or work required. Some boundaries are deliberate. |
| Unproved | 5 | Cost still needs evidence for Policies, Language, Expressions, Program and Timing. |
| Inapplicable | 19 | The responsibility belongs elsewhere or the question has no meaning for this owner. See the matrix legend. |

The inventory counts exported names including aliases. Run the ownership checker for current totals. It now descends into `Space.movement` and `Selection.Retarget`, which the old map skipped. Methods returned by builders, such as `rows:join`, and game-generated calls are reviewed with their owners. They are outside the count of exported names. Shared helpers have one primary route. An automated check catches missing routes, missing witnesses and malformed assessments. It cannot prove behavior or notice every semantic change behind an existing name.

Apply the [five public surfaces](../goal/engine-design.md) separately. An internal record, a trusted host read, an allowed Ability expression, a viewer-safe answer and a discoverable authoring operation provide different guarantees. A query does not grant permission to intervene.

## What an author can already do

Quali's enemy filter (`quali-on-strata/games/quali/definitions/abilities/filters.lua`) narrows current enemies with `record={event=Event.AttackDeclared,during=lastTurn}`. This is the target form. The game supplies the meaning of enemy, attack and turn. Strata finds the evidence. “Was an enemy when it attacked” additionally requires evaluating the relationship at the event. Current control alone cannot answer it.

[Scoped measurement](../../tests/features/outcomes/discovery/contract_scoped_history.lua) asks for `C.measure(pulse,"Hit")`. Two recipients are each assigned five. One receives three after prevention. The other has four health left and receives four. The gain is seven. Neither an earlier hit nor an unrelated nested action adds to it, although both remain observable. A second version caps the gain at the recipient's **pre-hit** health of four. The test also probes without mutation, restores, replays and casts again.

[Two-action participation](../../tests/features/outcomes/grouping/contract_result_join.lua) uses the existing public join. This example comes from the executable test. `key` is either `"subject"` or `"visit"`.

```lua
local solo=C.capture("solo",a.invoke("Solo"))
local finale=C.capture("finale",a.invoke("Finale"))
local function by(row) return row:role(key) end
local both=solo:outcomes("Points"):join(finale:outcomes("Points"),{by=by})
local choices=both:each("pair",function(left,right)
    local unit=left.first:role("subject")
    local total=a.add(left:sum(),right:sum())
    return {a.when(a.invoke("Present",unit),{a.invoke("Accept",unit,total)})}
end)
return D.ability("Both","",{solo:run(),finale:run(),choices})
```

The repeated contributor gets seven once. A performer who left and returned under another controller qualifies for eight by entity and zero by visit. Absent and one-sided contributors receive no offer. Only the current controller can answer. Saving during either prompt and rejecting a wrong answer preserve the results without repeating either action. [Additional cases](../../tests/features/outcomes/grouping/contract_outcome_sets.lua) exercise signed totals and three inputs.

## Where the contract runs out

### Grouped results before and after indexing

[Batch experiment](../../tools/audit/ownership_groups.lua), local Release build. Two actions each emit one unit of credit per distinct subject. Capture runs both actions. Reporting adds an intersection, two sums and one report per subject. The public declaration stayed the same as the implementation changed during the audit. Times are median CPU milliseconds for five successful submissions on fresh forks, excluding fork and save. Each successful report must have the right subject, order and total. A failure must leave the saved state identical.

| Subjects per action | Capture on current build | Original join and report | Indexed join and report |
| ---: | ---: | ---: | ---: |
| 4 | 0.014 | 0.043 | 0.025 |
| 8 | 0.009 | 0.120 | 0.040 |
| 16 | 0.013 | 0.360 | 0.095 |
| 24 | 0.013 | 0.775 | 0.101 |
| 32 | 0.032 | 1.408 | 0.149 |
| 48 | 0.023 | Exhausted | 0.202 |
| 64 | 0.029 | Exhausted | 0.255 |
| 128 | 0.045 | Exhausted | 0.552 |
| 256 | 0.088 | Unmeasured | 1.075 |
| 512 | 0.162 | Unmeasured | 2.162 |
| 1,024 | 0.318 | Unmeasured | Exhausted |
| 2,048 | 0.689 | Unmeasured | Exhausted |

The original join checked earlier anchors and filtered each source again for each distinct key. With all keys distinct, work grew quadratically. [The public plan](../../lua/standard/outcomes/authoring/groups.lua) now asks for [typed indexes](../../src/catalog/grouping.cpp) once per input. [The runtime](../../src/runtime/grouping.cpp) preserves first appearance and searches ordered keys. The author still supplies just the grouping rule. [Composite keys](../../tests/features/outcomes/grouping/contract_event_index.lua) can preserve input order even when it differs from journal order. [Frozen projections](../../tests/features/outcomes/grouping/outcome_index.lua) keep the original grouping across a change and a prompt, for both distinct and duplicate keys.

“Exhausted” refers to the [65,536 execution budget](../../src/runtime/world.hpp). The [separate event window limit](../../src/runtime/events.cpp) was never approached. The first sampled failure moved from 48 to 1,024. These are sampled sizes, not exact thresholds. Both builds rolled back cleanly. The headless regression requires 512 subjects with ordered, exact reports. It imposes no wall-clock threshold. Check memory and key skew before extrapolating.

The [checkpoint probe](../../tools/audit/outcome_storage.lua) holds the emitted facts and input list fixed. With 512 events, the baseline save was 75,161 bytes. A single index with one shared key added 4,208 bytes. An index with 512 distinct event keys added 32,824 bytes. Reading the subject field on every event independently added 57,344 bytes of recall history. Grouping by that field added 90,168 bytes in total. These are serialized bytes after one completed command. A safe storage optimization must preserve frozen projections during suspension and distinguish temporary index data from retained evidence.

[Indexed lookups](../../tools/audit/lookup.lua) behaved quite differently. With 1,024 unrelated entities, 24 command proposals took a median 21.005 ms scanning, 0.317 ms using the rulebook index and 0.021 ms warm. The [sparse test](../../tools/audit/sparse.lua) set up a million addressable cells, 100,000 entities and 50,000 activations in 0.477 s. For 1,024 viability decisions the medians were 3.147 ms cold and 0.200 ms warm. These are local comparisons for these particular rules. Neither workload exercises cross-action grouping.

### Four limits isolated with positive controls

[Paired probes](../../tools/audit/ownership_limits.lua) compare two routes to each question. They report current differences so improvements can change the answers.

| Question | Observation | Decision |
| --- | --- | --- |
| Can a viewer infer a concealed flag? | Both field reads were masked. [Explicit public legality](../../lua/viewer.lua) offers zero or one routes depending on that flag. [Default attempts](../../tests/features/player/decisions/offered_routes.lua) produce one in both states and suppress forecasts and feedback. | A game may deliberately publish legality. When it must remain secret, declare visible offers separately, revalidate submission and test reasons, route counts, arguments and stale views for disclosure. |
| Does “previous” identify a nested visit? | [History.previous](../../lua/standard/history.lua) passed a flat interval. In an outer visit with a mark before an inner visit of the same name, it returned false after both closed. Following the outer opening returned true at that checkpoint. | The name helper finds the latest matching start through the close. That works for alternating starts and ends. Use the [paired opening](../../lua/standard/time/clock/visits.lua) as the third argument to `History.previous` or use [exact bounds](../../tests/features/history/projection/history_intervals.lua). Both exclude subsequent marks. |
| Can a condition use normal boolean expressions? | [Condition](../../lua/standard/state/condition.lua) derives its field list from the returned predicate, including short-circuit branches. | The [treatment test](../../tests/features/settlement/conditions.lua) checks live and retained values. Historical rewriting remains subject-local. |
| Whose eligibility can a state change affect? | [Settlement](../../lua/standard/settlement/dependencies.lua) follows subject-relative reads through query bodies. A lookup keyed by the tested subject rechecks the old and current owners after reassignment, creation or retirement. | [Relay tests](../../tests/features/settlement/contract_settlement_dependencies.lua) check two hops and changed links. [Station tests](../../tests/features/settlement/contract_settlement_lookup.lua) distinguish direct and inverse reads of the same field, then verify the actual treatment receipt. Shared switches and composite lookups still need an explicit mapping. |
| Does a cached decision survive an unrelated edit? | The second probe reused the first evaluation. Changing another field on another object dropped retained decisions to zero. | [Revision-wide invalidation](../../src/api/decisions.cpp) is conservative and correct. Measure mixed edits and reads before adding dependency tracking. |

### Other boundaries to keep explicit

- **Evidence and access.** [Trusted history](../../lua/standard/history.lua) can inspect a field at an occurrence. [Restricted authors](../../src/catalog/ability.cpp) use [declared public outcomes](../../lua/standard/outcomes/compilation/adapters.lua). Offer an authorized historical reading of a declared relationship where needed. Never give an Ability arbitrary snapshot reads to recover a single fact.
- **Query work.** [Host search](../../src/api/search.cpp) can build indexes on first use. A keyed historical count can avoid listing rows. A predicate may materialize a window before stopping at its first match. [Relationship filters](../../lua/standard/selection/filter.lua) can expand reachable members for one membership question. Measure rows touched for a miss and an early hit.
- **Lifetime.** [Transactions](../../src/runtime/transaction.cpp) can commit a waiting state. Failing a later answer cannot by itself reverse a previous input. Verify [compensation](../../tests/features/payment/settlement/commitment.lua) and [obligations](../../tests/features/payment/accounts/contract_obligations.lua) across a changed payer, invalid target and restore.
- **Attribution.** A [copy](../../lua/standard/timing/reactions/evidence.lua) can have a different authority, template, originating controller and current controller. [Replay](../../src/runtime/replay.cpp) requires branch-valid references. Check a copied, retargeted action after departure, re-entry and a discarded branch with the same numeric positions.

## What Magic Ref changed in this audit

The `mtg-ref` comparison uses local Forge revision `9d1e21ce79` and XMage revision `51fb7aa9ae`. These examples supply tests of meaning. The reference games' implementation choices do not determine Strata's rules.

| Evidence | Consequence for Strata |
| --- | --- |
| [Forge Brightflame](https://github.com/Card-Forge/forge/blob/9d1e21ce79/forge-gui/res/cardsfolder/b/brightflame.txt) uses a turn-based damage expression. [XMage Brightflame](https://github.com/magefree/mage/blob/51fb7aa9ae/Mage.Sets/src/mage/cards/b/Brightflame.java) adds returned damage amounts. | Test the exact invocation with earlier, nested and prevented contributions. The spelling in Forge alone establishes no defect. Covered in scoped measurement. |
| [Forge Drain Life](https://github.com/Card-Forge/forge/blob/9d1e21ce79/forge-gui/res/cardsfolder/d/drain_life.txt) and [XMage Drain Life](https://github.com/magefree/mage/blob/51fb7aa9ae/Mage.Sets/src/mage/cards/d/DrainLife.java) combine an earlier limit and a later result. | Preserve when each value was taken. Covered by the capped case. |
| [Sharuum regression](https://github.com/magefree/mage/blob/51fb7aa9ae/Mage.Tests/src/test/java/org/mage/test/cards/copy/SharuumTheHegemonTest.java) | A trigger can be observed before settlement makes a target available. Test admission after settlement and loss of the target before resolution. |
| [Zilortha regression](https://github.com/magefree/mage/blob/51fb7aa9ae/Mage.Tests/src/test/java/org/mage/test/cards/single/iko/ZilorthaStrengthIncarnateTest.java) | Remove a standing effect and require reconsideration of already damaged subjects without another hit. |
| [Forge replacement handling](https://github.com/Card-Forge/forge/blob/9d1e21ce79/forge-game/src/main/java/forge/game/replacement/ReplacementHandler.java) | Re-evaluate eligibility after each replacement. Pause after one choice, restore and check proposal identity, remaining options and exact consumption. |

The last three remain open test cases.

## How this affects Quali

A 16 December compiler inventory admitted 372 of 438 printings and 700 of 837 slots. Of the admitted printings, 347 came through the importer and 25 through direct authoring. Of the other 137 slots, 79 were rejected and 58 were held with a sibling. Trigger and Continuous account for 30 and 23 rejections respectively. These numbers describe the overlay at that snapshot. The consumer tests (`quali-on-strata/games/quali/docs/gameplay-coverage.md`) track behavior separately. Neither count measures missing engine features.

- Exact shape matching (`quali-on-strata/games/quali/content/corpus/matches.lua`) rejects an additional clause even when all parts may be expressible. First write the smallest equivalent declaration directly. If it works, fix the translation and keep rejection of unknown clauses.
- Alternative payment translation (`quali-on-strata/games/quali/content/corpus/compile.lua`) restricts terms to Aura or Energy. Check a heterogeneous alternative directly through standard payment before attributing rejection to the engine. Quali still decides which costs a card permits.
- Position translation (`quali-on-strata/games/quali/content/corpus/position.lua`) needs a live test when a printed modifier is removed. Damage history (`quali-on-strata/games/quali/definitions/rules/health/damage_history.lua`) is a useful comparison for deriving answers from shared evidence.
- The survey recorded 151 resolved Action slots, 89 Swift and 34 Trigger. It recorded zero Continuous or Immediate resolutions. Continuous effects need evidence of application and withdrawal. Verify Immediate timing against priority. Five accepted differences remain in differential testing. This audit adds no slot coverage.

## Implementation order and exit tests

1. **Check disclosure before exposing an interaction.** Pair worlds that differ only in concealed facts. Compare visible routes, previews, expansion, refusal reasons and stale submissions. Test deliberate disclosure separately. Preserve authoritative validation.
2. **Close temporal and settlement gaps.** Carry paired intervals through the existing filter, specify which historical relationships an author may inspect and test short-circuit guards. Run the three research challenges above, then vary payer and controller during suspension. Keep evidence, eligibility, admission and settlement distinct.
3. **Measure work beyond the indexed case.** Compare distinct, repeated and composite keys at fixed result size. Separate capture, matching, reduction, reporting and retained list storage. Exercise a saved prompt with an invalidated recipient. Keep the execution limit in place and identify which work dominates before changing it.
4. **Use the hardest remaining slots as independent checks.** Start with trigger and target combinations. For each failure, compare a direct declaration and the imported one under the same rules. Fix missing evidence or missing public operations once in Strata. Keep game policy and translation in the consumer. Require an unrelated second use and a negative control before closing the matrix entry.

## Review by capability across the engine

Run `python3 -B tools/audit/ownership.py --gaps` to locate bounded or unverified claims by capability. Use `--gaps attribution --sources` to see the affected owners, each row’s remaining limits and the implementations to check. Use `--gaps composition --list` for the corresponding public entry points. The inventory still checks every owner before filtering. Counts describe the judgments in the matrix. A working route or a green test alone cannot establish all twelve guarantees.

## Reproduce from the Strata root

```sh
python3 -B tools/audit/ownership.py --list --sources
cmake -S . -B build/relationships -DCMAKE_BUILD_TYPE=Release
cmake --build build/relationships -j3
ctest --test-dir build/relationships --output-on-failure -j3
lib="$PWD/build/relationships/libstrata.dylib"
luajit tools/audit/ownership_limits.lua "$lib"
luajit tools/audit/ownership_groups.lua "$lib"
luajit tools/audit/outcome_storage.lua "$lib"
luajit tools/audit/lookup.lua "$lib" scan
luajit tools/audit/lookup.lua "$lib"
luajit tools/audit/sparse.lua "$lib"
```

Use the local shared library suffix. The inventory needs Python and LuaJIT. The two contract tests and the 512-subject check run with the headless suite. The four contrasts and full scaling sweep run separately so current limitations never become expectations for a passing build.

## Verification and resolution follow-up, 16 December

- **Checks.** A hole before a requirement once removed the remaining checks before admission. Constructors and lowering now enforce the [same list contract](../../lua/sequence.lua). The [static analysis control](../../tests/features/authoring/analysis/analysis.lua) recognizes lazy branches. [Exploration](../../tests/features/authoring/analysis/explore.lua) owns input enumeration and delegates classification to the live progress owner. The host still knows the external release model.
- **Queue.** The original 16-type scan exhausted execution fuel at 1,000 jobs. [One ranked selection](../../src/runtime/work.cpp) seeks eligible positions per operation type, charging one step per distinct pending type. The [scale test](../../tests/features/queue/selection/rank_scale.lua) drains 1,504 jobs from 16 types in one input under both tie orders and checks changed rank fingerprints, rollback and replay. [Priority](../../tests/features/match/priority/priority_policy.lua) and [standalone settlement](../../tests/features/timing/execution/resolution.lua) share one selection plan. The [derived order](../../tests/features/queue/selection/ranked_updates.lua) tracks origin and operation through rollback, rewrite, cancellation and copies. End removals use a deque. Buried removals can still shift entries and the first write to a shared queue copies it.
- **Lifetime.** The [retention benchmark](../../tools/audit/retention.lua) rechecks identical checkpoints after restore and replay with a branch edited independently. Before the streaming change, at 20,000 commands, a local release build took 77.8/121.0 ms to save, 5.1/11.5 ms to fork, 47.3/77.1 ms to restore and 36.3/71.0 ms to replay (count/index). Peak resident sizes from `/usr/bin/time -l` were 400,539,648 and 593,821,696 bytes for the entire process, including coexisting copies and encoded buffers. These single runs characterize this workload only. See [checkpoint growth](../../docs/performance.md#compare-retained-history).
- **Extension cost.** Keep [per-combination evidence](extension-cost.md) separate from throughput and inventory. An entry counts one tested behavior. A successful batch does not establish coverage of every combination.

[Streamed checkpoints](../../src/session/transfer.cpp) share the existing layout, checksum and validation. A 40,000-input indexed match reached 75,880,165 bytes and retained all 440,000 rows across restore and replay. The [suspended command test](../../tests/features/session/checkpoint_stream.lua) also exercises checksum failure, writer refusal and short reads. The legacy C buffer size remains bounded. The transfer block size is 64 KiB. The live match still needs memory for its history.

[Finite exploration](../../lua/analysis/positions.lua) uses a host-supplied equivalence key. Terminal reachability is an explicit game requirement. No terminal-path verdict is issued on partial exploration. The trusted session identifies pending choosers even if the model omitted them. A mistaken host equivalence key or omitted command can still invalidate a conclusion.
