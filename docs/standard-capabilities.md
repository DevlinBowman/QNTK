# Strata standard library · Capability guide

[Public Lua surface](../libs/strata/lua/standard.lua) · [Scope definitions](../libs/strata/lua/standard/authoring/scopes.lua)

Choose a scope by the job you want to do. Each linked signature opens its implementation. The 13 scopes and 301 direct names come from the public Lua surface. The smaller headings organize related calls for readers.

The scoped name `Std.Collections.Transfer` and short name `Std.Transfer` refer to the same function. The entries below use short names. Argument lists include optional arguments. Select a signature for defaults and exact requirements.

The three standard families accepted by `Strata.Concept` are `Std.Thing`, `Std.Participants` and `Std.Zone`. The corresponding directory entries are `Std.Thing`, `Std.DefineParticipants` and `Std.DefineZone`. Use the family itself inside `Concept(...)`. For other calls, use their public Lua signatures. A game controls which operations it exposes to content through its rulebook.

Operations generated for a declaration and methods on returned handles fall outside the direct call count.

| Scope | Calls | Use it to… |
| --- | ---: | --- |
| [Authoring](#authoring) | 40 | Name concepts, rules and actions. Declare inputs, bind symbols and install content. |
| [Operations](#operations) | 35 | Compose commands, queries, facts, permissions and procedures into a rulebook. |
| [State](#state) | 17 | Create subjects, track presence and traits, and constrain quantities and resources. |
| [Collections](#collections) | 11 | Relate subjects, attach them, transfer members between zones, shuffle and distribute. |
| [Space](#space) | 26 | Describe grids, offsets, ranges and patterns. Move, place or exchange occupants. |
| [Turns](#turns) | 12 | Choose participants, pass priority, limit actions and determine match results. |
| [Time](#time) | 8 | Advance clocks, schedule work and expire effects. |
| [Choices](#choices) | 39 | Filter candidates, select targets, confirm choices and retarget. |
| [Costs](#costs) | 31 | Declare actions, link costs, reserve resources and inspect payment receipts. |
| [Execution](#execution) | 40 | Order pending work, run programs, copy actions and resolve queues or stacks. |
| [Intervention](#intervention) | 17 | Watch occurrences, dispatch reactions, replace, prevent or veto proposed changes. |
| [Consequences](#consequences) | 6 | Declare consequences and reconsider mandatory rules until the state settles. |
| [Inspection](#inspection) | 19 | Read history, expose decisions to players and define takeback scopes. |

## Authoring

**`Std.Authoring`** · Name concepts, rules and actions. Declare inputs, bind symbols and install content.

### Name a game concept

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.Concept(name)`](../libs/strata/lua/standard/authoring/definition.lua#L142) | Give a game concept a name or select a standard family for a named declaration. | Pass a name for a schema, or pass Std.Thing, Std.Zone or Std.Participants for a named declaration. |
| [`Std.Thing(game, name)`](../libs/strata/lua/standard/authoring/definition.lua#L153) | Define a family of named data in a game catalog. Also serves as the standard for a generic entity declaration. | Use Concept(Std.Thing) with field checks, or call the constructor with a catalog and name. |
| [`Std.Action(name)`](../libs/strata/lua/standard/authoring/definition.lua#L162) | Define a reusable family of actions with checked arguments and a build contract. | Supply a name, then a table of input checks. Add a builder when defining execution. |
| [`Std.Rule(name)`](../libs/strata/lua/standard/authoring/rule.lua#L11) | Declare a fact to publish when a condition holds on an operation’s inputs and entry state. | Name the rule, then supply on, when, publish and fields. |
| [`Std.Definitions()`](../libs/strata/lua/standard/definitions.lua#L12) | Collect related declarations and assemble their fields and executable definitions. | Create a group before binding named declarations with defineAll. |
| [`Std.Catalog(options)`](../libs/strata/lua/standard/symbols.lua#L8) | Create the symbol catalog that links declarations, checks references and records their relationships. | Pass the catalog to the definitions group before compiling the assembled specification. |

### Specify inputs

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.ParameterText(value, path)`](../libs/strata/lua/standard/authoring/parameter.lua#L138) | Check a text value and report the offending property on failure. | Use the function itself as a field check. Call it with a value and path for explicit validation. |
| [`Std.ParameterInteger(minimum, maximum)`](../libs/strata/lua/standard/authoring/parameter.lua#L12) | Build an integer check with optional lower and upper bounds. | Call with optional bounds and use the returned check on a field. |
| [`Std.ParameterAction(value, path)`](../libs/strata/lua/standard/authoring/parameter.lua#L143) | Check that a value refers to a declared Action. | Use as the field check where content must supply an Action reference. |
| [`Std.ParameterOffset(pair, path)`](../libs/strata/lua/standard/space/patterns/offsets.lua#L28) | Validate a single coordinate offset. | Pass as a check for each coordinate pair in an offset list. |
| [`Std.ParameterPattern(width, height)`](../libs/strata/lua/standard/authoring/parameter.lua#L74) | Check a declared set of offsets against its spatial bounds. | Supply the spatial bounds first, then apply the check to a pattern. |
| [`Std.ParameterOneOf(options)`](../libs/strata/lua/standard/authoring/parameter.lua#L95) | Restrict a value to a declared set of alternatives. | Supply the allowed values once and reuse the resulting check across declarations. |
| [`Std.ParameterMany(check)`](../libs/strata/lua/standard/authoring/parameter.lua#L124) | Apply one check to every value in a sequence. | Wrap the item check when the field accepts a sequence. |
| [`Std.ParameterOptional(check, default)`](../libs/strata/lua/standard/authoring/parameter.lua#L113) | Allow a value to be omitted and optionally supply its default. | Wrap a field check and supply a default only when omission has a defined value. |
| [`Std.ParameterRole(role, check)`](../libs/strata/lua/standard/authoring/parameter.lua#L28) | Mark a parameter for setup, cost or argument use while keeping its original check. | Wrap a check to tell the builder when its input is needed. |
| [`Std.ParameterBounds(check)`](../libs/strata/lua/standard/authoring/parameter.lua#L39) | Read the lower and upper limits from a bounded parameter check. | Pass the bounded check itself when deriving valid choices. |
| [`Std.ParameterDescribe(check)`](../libs/strata/lua/standard/authoring/parameter.lua#L46) | Inspect the type, role and constraints known for a parameter. | Give an editor the original check to inspect its constraints. |
| [`Std.ParameterInputs(fields)`](../libs/strata/lua/standard/authoring/parameter.lua#L53) | Derive runtime parameters, argument expressions and admission requirements from checked fields. | Supply the checked fields when constructing the operation’s signature. |
| [`Std.Options(items, encode)`](../libs/strata/lua/standard/authoring/options.lua#L7) | Keep an ordered set of integer choices consistent across menus and rule checks, including gaps. | Pass the ordered items and an encoder when mapping choices to integers. |

### Identify and connect declarations

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.Symbol(kind, name, contract)`](../libs/strata/lua/symbol.lua#L87) | Create a typed reference with a stable name and contract. | Declare the reference before building operations that need to share its identity. |
| [`Std.Executable(kind, name, spec)`](../libs/strata/lua/symbol.lua#L94) | Attach a builder to a symbol so its implementation and public contract travel together. | Supply the implementation builder as part of the symbol specification. |
| [`Std.Binding(name, concept, fields)`](../libs/strata/lua/symbol.lua#L207) | Name a value of a declared type for one use within a composition. | Create a local name for a particular use of a declared concept. |
| [`Std.SymbolsArgument(definition, key)`](../libs/strata/lua/standard/symbols/applications.lua#L13) | Refer to an integer or boolean argument supplied at an application of a definition. | Use the original definition and an argument key in a composition. |
| [`Std.SymbolsBound(value)`](../libs/strata/lua/symbol.lua#L218) | Test whether a handle represents a local binding. | Call while assembling a fragment that accepts a local reference. |
| [`Std.SymbolsIs(value, kind)`](../libs/strata/lua/symbol.lua#L106) | Test whether a value is a declared symbol of the requested kind. | Use during validation to check a reference before linking it. |
| [`Std.SymbolsName(value, kind)`](../libs/strata/lua/symbol.lua#L113) | Resolve a name and check the expected symbol kind when supplied. | Pass the expected kind when resolving a reference for a typed input. |
| [`Std.SymbolsExpansions(label, project, preserveCopies)`](../libs/strata/lua/standard/symbols/expansions.lua#L7) | Record a builder’s output and detect changes before another component consumes it. | Use in a builder that must verify its output again at consumption. |

### Follow a reference

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.DescribeSymbol(session, symbol)`](../libs/strata/lua/standard/symbols.lua#L24) | Read a symbol’s compiled contract and outgoing references from a session. | Supply a session and the declared symbol for a runtime description. |
| [`Std.SymbolsOrigins(book)`](../libs/strata/lua/standard/symbols.lua#L19) | Find the recorded sources of declarations in an assembled rulebook. | Pass the assembled book to inspect declaration provenance before play. |
| [`Std.SymbolsUsedBy(session, symbol)`](../libs/strata/lua/standard/symbols.lua#L33) | Find the declarations and application sites that use a symbol. | Supply the session and referenced symbol to trace its consumers. |
| [`Std.SymbolsUsersPage(session, symbol, index)`](../libs/strata/lua/standard/symbols.lua#L28) | Read one page of incoming references for a widely used symbol. | Request a particular page when a symbol has many recorded uses. |
| [`Std.SymbolsExplain(session, event, expected)`](../libs/strata/lua/standard/symbols.lua#L44) | Trace an occurrence back to its declared meaning and check an expected identity. | Give the session an event and the expected reference to inspect that use. |

### Install content and use results

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.ContentInterface(book)`](../libs/strata/lua/standard/content.lua#L50) | Give content authors callable handles for the operations the rulebook exports. | Obtain the exported operations from a prepared book before building content. |
| [`Std.ContentDescribe(book, options)`](../libs/strata/lua/standard/content.lua#L36) | List exposed signatures and requested semantic information for tools and editors. | Pass the book and choose which contract details to expose to tooling. |
| [`Std.ContentInputMapper(book, properties, transform)`](../libs/strata/lua/standard/authoring/vocabulary/input_mapper.lua#L51) | Build a transformation of declared inputs using the book’s signatures and property references. | Supply a property map and transformation when adapting declared inputs. |
| [`Std.ContentCheck(library, book, abilities, onError, onWarning)`](../libs/strata/lua/standard/content.lua#L105) | Check an expansion against the rulebook and report errors and warnings. | Run against the intended library and book before installing abilities. |
| [`Std.ContentInstall(book, abilities)`](../libs/strata/lua/standard/content.lua#L89) | Build and install authored abilities against the rulebook’s exposed interface. | Pass the authored ability collection to the book that supplies its interface. |
| [`Std.ContentCapture(key, call)`](../libs/strata/lua/standard/content.lua#L69) | Name one call so later steps can read its result and outcomes without repeating it. | Wrap the call at its use site and refer to the chosen key in later steps. |
| [`Std.ContentMeasure(call, event, subject)`](../libs/strata/lua/standard/content.lua#L61) | Measure a call through a specified public occurrence, optionally by subject. | Bind the measurement to the call’s event and optionally restrict the subject. |
| [`Std.ContentOccurrence(event, position)`](../libs/strata/lua/standard/content.lua#L65) | Read the public roles and fields of an occurrence at a known position. | Provide an event and position when an effect needs a recorded role. |

## Operations

**`Std.Operations`** · Compose commands, queries, facts, permissions and procedures into a rulebook.

### Define executable behavior

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.Command(name, params, body, result, value)`](../libs/strata/lua/standard/definition.lua#L60) | Define an operation the host can submit as a game input. | Include in the rulebook when the host should be able to submit this input. |
| [`Std.Procedure(name, params, body, result, value)`](../libs/strata/lua/standard/definition.lua#L60) | Define a callable sequence of effects, optionally returning a result. | Reference from another operation when the work belongs inside its execution. |
| [`Std.Query(name, params, result, value)`](../libs/strata/lua/standard/definition.lua#L125) | Define a read-only calculation with a declared return type. | Supply a result type and an expression. Use the returned definition in read paths. |
| [`Std.GuardedQuery(name, params, result, condition, value, fallback)`](../libs/strata/lua/standard/definition.lua#L130) | Evaluate a calculation only when its guard passes and return a fallback otherwise. | Specify a condition and a fallback compatible with the query’s result type. |
| [`Std.Ability(name, params, body, result, value)`](../libs/strata/lua/standard/definition.lua#L60) | Define an ability body for use within the rulebook’s ability boundary. | Place the effect steps in an ability definition and connect it to the invoking rule. |
| [`Std.Interrupt(name, params, body, result, value)`](../libs/strata/lua/standard/definition.lua#L60) | Define an input that can run while another execution is suspended. | Define the permitted input for use during suspended work. |
| [`Std.Invoker(definition)`](../libs/strata/lua/standard/definition.lua#L67) | Build a callable reference using an existing program’s signature. | Pass a definition once, then call the resulting handle with its arguments. |
| [`Std.Parameters(params)`](../libs/strata/lua/inputs.lua#L21) | Read the ordered argument names from a signature. | Pass the declared signature when adapting a call to another operation. |

### Turn a rule into an operation

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.RulebookConcept(name, spec)`](../libs/strata/lua/standard/rulebook.lua#L38) | Compile the predicate that decides whether a subject belongs to a concept. | Use when membership depends on a predicate over a subject. |
| [`Std.Relation(name, spec)`](../libs/strata/lua/standard/rulebook.lua#L54) | Check the types of both endpoints and the relationship between them. | Supply both ends of the relation and the condition connecting them. |
| [`Std.RulebookAction(name, spec)`](../libs/strata/lua/standard/rulebook.lua#L85) | Compile one action’s requirements, eligibility query and execution procedure together. | Provide the action’s requirements and effects together to derive eligibility. |
| [`Std.Assessment(name, params, checks)`](../libs/strata/lua/standard/rulebook.lua#L73) | Build an eligibility query for checks whose caller supplies the continuation. | Use named checks when a caller supplies what happens after acceptance. |
| [`Std.Selector(name, spec)`](../libs/strata/lua/standard/selection.lua#L43) | Find candidates of the required kind and optionally constrain them by a relationship. | Bind a candidate kind and any relationship required by the calling rule. |
| [`Std.Choose(name, spec)`](../libs/strata/lua/standard/selection.lua#L76) | Ask for a valid choice and follow a declared recovery path if it becomes unavailable. | Specify the choice and how the rule recovers if the selection becomes invalid. |
| [`Std.Resolution(name, spec)`](../libs/strata/lua/standard/resolution/decision.lua#L6) | Select the next pending work item and apply its resolution plan. | Supply the pending source and the policy that resolves its next item. |

### Check and intervene

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.Proposal(name, params, checks, apply, result, value)`](../libs/strata/lua/standard/definition.lua#L80) | Define a procedure with a boundary between checking a proposal and applying it. | Separate checks from application so another rule can intervene at that boundary. |
| [`Std.Admit(definition, steps)`](../libs/strata/lua/standard/composition/transformations.lua#L34) | Insert extra checks before a proposal is admitted. | Apply to an existing proposal with the additional admission steps. |
| [`Std.Intercept(definition, step)`](../libs/strata/lua/standard/composition/transformations.lua#L38) | Insert a step at the intervention point of a proposal. | Supply the proposal definition and the step to insert before application. |
| [`Std.Permission(permission, params)`](../libs/strata/lua/standard/rulebook/permission.lua#L70) | Declare the terms under which an operation may proceed. | Bind the permission to the operation’s parameter contract. |
| [`Std.Extend(book, permission, specs)`](../libs/strata/lua/standard/rulebook/permission.lua#L88) | Apply additional permission cases to a rulebook. | Apply permission contributions to the book before publishing the result. |
| [`Std.Redirect(book, target, parameter, contributions)`](../libs/strata/lua/standard/rulebook/redirect.lua#L8) | Apply declared redirections to a particular input of a target operation. | Target a named parameter of an existing operation and supply its contributions. |
| [`Std.Explain(session, event, permission)`](../libs/strata/lua/standard/rulebook/permission.lua#L112) | Inspect the evidence for a permission decision at an occurrence. | Supply the session, recorded event and permission whose decision you need. |

### Publish and observe facts

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.Fact(name, params)`](../libs/strata/lua/standard/definition.lua#L136) | Give an observable event a name and an ordered payload. | Declare the payload before composing publishers or observers. |
| [`Std.Context(fact, fields)`](../libs/strata/lua/standard/definition.lua#L141) | Describe which fields of a fact have public meaning for consumers. | Attach public field meanings to the fact that owns the payload. |
| [`Std.Emit(fact, fields)`](../libs/strata/lua/standard/definition.lua#L42) | Publish a fact using named fields in its declared order. | Insert into an effect sequence when no later step needs the occurrence value. |
| [`Std.Publish(fact, fields)`](../libs/strata/lua/standard/definition.lua#L43) | Publish a fact and make its occurrence available as a value. | Use the returned occurrence in a subsequent expression or step. |
| [`Std.EventRule(phase, name, on, body)`](../libs/strata/lua/standard/definition.lua#L151) | Run a named rule before or after a specified operation or event. | Bind the response to the selected phase of an existing operation or event. |

### Compose and expose

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.Steps(...)`](../libs/strata/lua/standard/definition.lua#L15) | Join step lists while preserving their existing application links. | Combine fragments in execution order and retain their application references. |
| [`Std.Compose(setup, ...)`](../libs/strata/lua/standard/composition/fragments.lua#L38) | Combine initial state and rulebook fragments into one specification. | Pass initial setup followed by each rulebook fragment before compilation. |
| [`Std.Scope(definition, role)`](../libs/strata/lua/standard/definition.lua#L91) | Mark an execution boundary as an action or a chain for later attribution. | Apply to the definition whose execution should carry the chosen role. |
| [`Std.AsAction(definition, public)`](../libs/strata/lua/standard/definition.lua#L117) | Give a procedure an action boundary and set its exposure. | Wrap an existing procedure and choose whether to expose it publicly. |
| [`Std.DispatchRoute(family, key, definition)`](../libs/strata/lua/standard/definition.lua#L145) | Associate a key in a dispatch family with a particular executable definition. | Register a definition under the key used by its dispatch family. |
| [`Std.Expose(definition, public)`](../libs/strata/lua/standard/definition.lua#L98) | Set whether a query or procedure is available through the content interface. | Set visibility on a query or procedure before building the content interface. |
| [`Std.Export(definition)`](../libs/strata/lua/standard/definition.lua#L111) | Require a query or procedure to be public and reject a conflicting private declaration. | Use on a definition that must remain available to content authors. |
| [`Std.PublishRulebook(book, policy)`](../libs/strata/lua/standard/rulebook/publish.lua#L41) | Apply an exposure policy to a rulebook and refresh its linked records. | Supply the assembled book and its exposure policy after composition. |

## State

**`Std.State`** · Create subjects, track presence and traits, and constrain quantities and resources.

### Create and track subjects

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.CreationCatalog(spec)`](../libs/strata/lua/standard/creation/catalog.lua#L80) | Register shared models and allocate independent entity IDs during setup. | Use during setup to register models before allocating live copies. |
| [`Std.DefineCreation(name, spec)`](../libs/strata/lua/standard/creation.lua#L45) | Define how a new subject is created during play. | Supply a named creation policy when rules can create subjects during play. |
| [`Std.CreationLibrary()`](../libs/strata/lua/standard/creation/evidence.lua#L19) | Install the shared evidence needed to trace creation. | Compose once with the fragments that publish creation evidence. |
| [`Std.CreationInspect(s, actor, instance)`](../libs/strata/lua/standard/creation/evidence.lua#L39) | Read the creation evidence for one instance from an actor’s perspective. | Read from a session using the viewing actor and the instance identity. |
| [`Std.DefinePresence(name, spec)`](../libs/strata/lua/standard/presence.lua#L105) | Track individual visits so leaving and returning can be distinguished. | Bind to the entry and exit conditions that distinguish separate visits. |
| [`Std.DefineCondition(name, spec)`](../libs/strata/lua/standard/state/condition.lua#L59) | Derive a condition’s current and prior truth and signal changes. | Supply a truth test and the transitions that should be observed. |

### Count and allocate

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.DefineQuantity(name, spec)`](../libs/strata/lua/standard/state/quantity.lua#L60) | Define a bounded count and how changes to it are calculated. | Set the bounds and change rules where the count is declared. |
| [`Std.QuantityField(value)`](../libs/strata/lua/standard/state/quantity.lua#L51) | Retrieve the underlying field of a quantity for other calculations. | Pass the quantity handle to another calculation that needs its storage field. |
| [`Std.DefineResource(name, spec)`](../libs/strata/lua/standard/resource.lua#L27) | Define a resource and the operations that govern its balance. | Supply a balance definition and the policy for changing it. |
| [`Std.Allocation(name, default, spec)`](../libs/strata/lua/standard/state/allocation.lua#L121) | Track held and available amounts and apply the chosen allocation order. | Specify the initial amount and how competing reservations are handled. |

### Evaluate traits and modifiers

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.TraitsActive(trait, subject)`](../libs/strata/lua/standard/traits.lua#L6) | Test whether a trait applies after suppression. | Use in a condition with a trait reference and subject expression. |
| [`Std.TraitsHas(traits, property, subject)`](../libs/strata/lua/standard/traits.lua#L25) | Check whether any active trait grants a property. | Give the rule the trait set and the property it needs to test. |
| [`Std.TraitsPrevents(traits, permission, subject)`](../libs/strata/lua/standard/traits.lua#L29) | Check whether active traits prohibit a permission. | Check the subject’s traits against the permission under consideration. |
| [`Std.DefineModifiers(name, spec)`](../libs/strata/lua/standard/modifiers.lua#L78) | Define how layered contributions modify a base value. | Declare the layer set before applying it to calculations or events. |
| [`Std.ModifiersQuery(name, params, result, target, base, layers)`](../libs/strata/lua/standard/modifiers.lua#L70) | Read the value after applying the declared modifier layers. | Choose this form when the layered result must be readable without effects. |
| [`Std.ModifiersProcedure(name, params, result, target, base, layers)`](../libs/strata/lua/standard/modifiers.lua#L114) | Apply modifier layers through a procedure that can perform effects. | Choose this form when evaluating a layer can perform work. |
| [`Std.ModifiersAmend(name, event, key, target, layers)`](../libs/strata/lua/standard/modifiers.lua#L118) | Apply modifier layers to a named value of an event. | Target a specific event field and supply the layers that may change it. |

## Collections

**`Std.Collections`** · Relate subjects, attach them, transfer members between zones, shuffle and distribute.

### Define membership

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.DefineZone(name, spec)`](../libs/strata/lua/standard/membership/define.lua#L71) | Build an owned collection with membership checks, operations and entry and exit facts. | Use Concept(Std.Zone) for named membership, or supply the zone name and spec directly. |
| [`Std.ZoneField(name, spec)`](../libs/strata/lua/standard/membership/field.lua#L2) | Give an ordered list native membership tracking, capacity and optional exclusivity. | Use when assembling the underlying membership field for a collection. |
| [`Std.DefineRelationship(name, spec)`](../libs/strata/lua/standard/membership/define.lua#L79) | Represent links between subjects with attachment, detachment and membership queries. | Declare the two subject roles and the rules for linking them. |
| [`Std.DefineAttachment(name, spec)`](../libs/strata/lua/standard/membership/attachment.lua#L156) | Connect a subject to a host and specify what follows when that link changes. | Supply the host relationship and the effects of attaching or detaching. |
| [`Std.Populate(zone, entities, shape)`](../libs/strata/lua/standard/membership/grid.lua#L25) | Create the initial cell entities for a grid zone from its shape. | During setup, pass the grid zone, entity collection and cell shape. |

### Move and distribute

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.Transfer(name, source, destination, spec)`](../libs/strata/lua/standard/membership/operations.lua#L71) | Define one checked move between membership endpoints and publish departure and arrival together. | Connect two bound zones. The calling rule supplies the owners and member. |
| [`Std.DefineDistribution(reference, input)`](../libs/strata/lua/standard/collections/distribution.lua#L84) | Plan how items go to recipients in rounds or blocks, subject to eligibility. | Declare how to order recipients and which items are eligible for each. |
| [`Std.Deal(reference, spec)`](../libs/strata/lua/standard/membership/deal.lua#L9) | Distribute the front of one zone’s list to recipients through ordinary transfers. | Specify the source and recipient policy for repeated transfers from the front. |

### Change order

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.ZoneShuffle(zone, owner)`](../libs/strata/lua/standard/membership/zone.lua#L12) | Randomize an owner’s list using the match’s random stream. | Insert into an effect sequence with the bound zone and owner expression. |
| [`Std.ZoneReorder(zone, owner, chooser)`](../libs/strata/lua/standard/membership/zone.lua#L18) | Let a chooser determine the order of an entire list. | Supply the owner separately from the participant who chooses the order. |
| [`Std.ZoneReorderPrefix(zone, owner, ordered, spec)`](../libs/strata/lua/standard/membership/zone.lua#L40) | Reorder a leading portion of a list and optionally send part to another zone. | Supply the reordered prefix and, for a transfer, the destination and count. |

## Space

**`Std.Space`** · Describe grids, offsets, ranges and patterns. Move, place or exchange occupants.

### Grid

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.Grid(name, spec)`](../libs/strata/lua/standard/space/grid.lua#L10) | Use a name and spec for coordinate queries, or one board table to create addressable cells. | Call directly with a named coordinate spec or supply a single board definition. |
| [`Std.MatchGrid(spec)`](../libs/strata/lua/standard/space/patterns/grid.lua#L133) | Bind a source and target to coordinate fields, dimensions and blocking rules for movement tests. | Bind the coordinate fields and blocker policy before testing movement. |
| [`Std.At(x, y, spec)`](../libs/strata/lua/standard/space/patterns/projection.lua#L74) | Look up the subjects at an absolute coordinate using the declared spatial filter. | Use a coordinate pair and a spatial filter in a rule expression. |
| [`Std.Neighbors(zone, origin, options)`](../libs/strata/lua/standard/space/neighbors.lua#L7) | List adjacent cells or occupants according to the zone’s neighborhood options. | Pass the grid zone and origin. Choose which adjacent subjects to return. |
| [`Std.SamePosition(zone, first, second)`](../libs/strata/lua/standard/space/movement.lua#L47) | Test whether two subjects share coordinates. | Use as a condition on two subjects in the same coordinate system. |

### Geometry

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.Offset(dx, dy)`](../libs/strata/lua/standard/space/patterns/offsets.lua#L33) | Express a single horizontal and vertical displacement. | Supply signed horizontal and vertical distances when building a pattern. |
| [`Std.Offsets(name)`](../libs/strata/lua/standard/space/patterns/offsets.lua#L37) | Name a validated set of relative points for reuse as a pattern. | Name the set first, then supply the relative points to validate. |
| [`Std.Patterns(name, storage)`](../libs/strata/lua/standard/space/patterns/catalog.lua#L49) | Build a catalog that stores multiple reusable patterns under one name. | Give related patterns a shared catalog and select their storage. |
| [`Std.Displacement(origin, forward, right, spec)`](../libs/strata/lua/standard/space/patterns/projection.lua#L42) | Turn forward and sideways distances into a displacement relative to an origin’s facing. | Supply the facing origin when translating relative distances into axes. |
| [`Std.Pattern(name, spec)`](../libs/strata/lua/standard/space/patterns/projection.lua#L160) | Compile a named footprint into a projection query and a single-subject test. | Name the footprint once and reuse its projection and membership test. |
| [`Std.Project(spec)`](../libs/strata/lua/standard/space/patterns/projection.lua#L100) | Find the subjects covered by a set of offsets from an origin. | Supply the origin and footprint when a calculation needs all covered subjects. |
| [`Std.Contains(projection, origin, item, source)`](../libs/strata/lua/standard/space/patterns/offset_range.lua#L8) | Test one subject against a projected footprint without enumerating every occupant. | Reuse a projection in a predicate for a single candidate. |
| [`Std.OffsetRange(name, spec)`](../libs/strata/lua/standard/space/patterns/offset_range.lua#L30) | Select a stored footprint by field and apply it relative to the origin. | Bind the field that selects which stored offsets apply to the subject. |
| [`Std.Range(zone, origin, radius, options)`](../libs/strata/lua/standard/space/range.lua#L10) | List cells or occupants within a given distance of the origin. | Request a candidate list using the zone, origin and radius. |
| [`Std.Within(zone, origin, target, radius)`](../libs/strata/lua/standard/space/range.lua#L6) | Test whether a target’s grid distance falls within a radius. | Use in an eligibility condition when the target is already known. |
| [`Std.Traversal(name, spec)`](../libs/strata/lua/standard/space/traversal.lua#L30) | Compute reachable cells by following permitted connections from a starting point. | Declare the allowed connections and constraints before requesting reachability. |

### Movement

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.CanAdvance(grid, offset, spec)`](../libs/strata/lua/standard/space/movement.lua#L172) | Check an offset against grid cells and blockers, with options for facing and jumps. | Pass the grid binding and offset. Configure facing and blocking in the spec. |
| [`Std.Destination(zone)`](../libs/strata/lua/standard/space/movement.lua#L64) | Derive the proposed destination coordinates from the moving unit and its displacement. | Use inside a movement definition where the displacement inputs are in scope. |
| [`Std.Destinations(zone, operation, subject, candidates)`](../libs/strata/lua/standard/space/movement.lua#L57) | Narrow a candidate list to destinations accepted by the movement operation. | Pass the actual movement operation when projecting legal destinations. |
| [`Std.Move(zone, name, spec)`](../libs/strata/lua/standard/space/movement.lua#L118) | Define a checked displacement on a grid with bounds and occupancy rules. | Call directly with a grid zone, operation name and movement policy. |
| [`Std.MoveTo(zone, operation, subject, destination)`](../libs/strata/lua/standard/space/movement.lua#L51) | Invoke a displacement-based move using the coordinates of a destination subject. | Invoke an existing move with a subject and destination reference. |
| [`Std.Place(zone, name, spec)`](../libs/strata/lua/standard/space/movement.lua#L138) | Put a subject at a grid position under the supplied placement policy. | Declare a placement operation for a zone and specify its occupancy policy. |
| [`Std.Exchange(zone, name, spec)`](../libs/strata/lua/standard/space/movement.lua#L151) | Swap two subjects’ positions together so both changes take effect in one batch. | Bind both participants to one exchange operation when the change must be atomic. |
| [`Std.LeaveGrid(zone, name, spec)`](../libs/strata/lua/standard/space/movement.lua#L106) | Remove an occupant from the grid and record where it departed. | Declare a departure operation against the zone whose position is cleared. |
| [`Std.MovementFacts(zone)`](../libs/strata/lua/standard/space/movement.lua#L15) | Define the departure and movement facts for a grid zone. | Use the zone’s fact definitions when wiring movement observers. |
| [`Std.InspectMovement(session, zone, event)`](../libs/strata/lua/standard/space/movement.lua#L32) | Read a recorded move’s participants and coordinates even if they have moved again. | Pass the session, zone and recorded event to read historical coordinates. |

## Turns

**`Std.Turns`** · Choose participants, pass priority, limit actions and determine match results.

### Participants and authority

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.DefineParticipants(name, spec)`](../libs/strata/lua/standard/participants/roster.lua#L58) | Establish roster order, eligibility, permission to act and succession. | Use Concept(Std.Participants) for a named roster, or pass a name and spec directly. |
| [`Std.DefinePriority(name, spec)`](../libs/strata/lua/standard/priority.lua#L97) | Determine who may respond, how priority passes and when work can resolve. | Supply the succession and response policy for the participant set. |
| [`Std.PriorityWindows(name, spec)`](../libs/strata/lua/standard/priority/windows.lua#L33) | Track nested opportunities to respond by the occurrence that opened each one. | Tie each response window to its opening occurrence when nesting is possible. |
| [`Std.DefineAllowance(name, spec)`](../libs/strata/lua/standard/allowance.lua#L64) | Limit uses per subject within a declared interval and expose the remaining amount. | Specify the subject, limit and interval that resets the available uses. |
| [`Std.DefineOnce(name, spec)`](../libs/strata/lua/standard/allowance/once.lua#L21) | Reserve a single opportunity across a pending decision, then consume or cancel that reservation. | Use when one opportunity must stay reserved while a decision is pending. |

### Match and outcome

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.MatchInstall(book, name, input)`](../libs/strata/lua/standard/match.lua#L145) | Connect the match to a clock and run automatic transitions until the next external decision. | Install the clock and progression policy into the assembled rulebook. |
| [`Std.MatchInspect(session, actor, name)`](../libs/strata/lua/standard/time/clock/inspect.lua#L21) | Read the current stage, holds and the specified actor’s priority rights. | Ask the session for the current rights of one actor under a named match. |
| [`Std.MatchOutcomes(name, entries)`](../libs/strata/lua/standard/match/outcomes.lua#L44) | Compile ending conditions and the matching action gates, including exhaustion of legal choices. | Supply ending conditions once to derive both results and action restrictions. |
| [`Std.MatchResult(name, spec)`](../libs/strata/lua/standard/match/result.lua#L102) | Evaluate the roster at a checkpoint and record the qualifying subjects before closing play. | Choose the checkpoint and the test each roster member must meet. |
| [`Std.MatchInspectResult(session, name, actor)`](../libs/strata/lua/standard/match/result.lua#L124) | Read a match result or report that play is ongoing. | Read from the named match in a session using the viewer’s authority. |
| [`Std.LastStanding(name, spec)`](../libs/strata/lua/standard/match/victory.lua#L27) | Derive the outcome from which participants survive the elimination checks. | Provide participant eligibility and elimination rules for the outcome check. |
| [`Std.ScoreVictory(name, spec)`](../libs/strata/lua/standard/match/victory.lua#L40) | Derive the outcome from participants’ scores and the declared victory conditions. | Specify the score source and the conditions under which it decides the outcome. |

## Time

**`Std.Time`** · Advance clocks, schedule work and expire effects.

### Clocks and transitions

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.Period(opening, closing)`](../libs/strata/lua/standard/history/period.lua#L13) | Name the current and most recently completed intervals of a repeating game period. | Define `Turn = Std.Period(BeginTurn, EndTurn)` once and reuse `Turn.this` and `Turn.previous`. |
| [`Std.Clock(spec)`](../libs/strata/lua/standard/clock.lua#L108) | Turn stages and their permitted transitions into a clock with a current stage and recorded boundaries. | Declare the stages and allowed transitions together before scheduling effects. |
| [`Std.PreviewTransition(session, actor, name)`](../libs/strata/lua/standard/time/clock/continuation.lua#L103) | Inspect the next transition for an actor without advancing the clock. | Ask the session what comes next for this actor without submitting input. |
| [`Std.ClockChoice(session, actor, name, boundary)`](../libs/strata/lua/standard/time/clock/continuation.lua#L136) | Recover the branch chosen at a particular clock boundary. | Provide the session, actor and specific clock boundary to recover the choice. |
| [`Std.Transition(session, name, event)`](../libs/strata/lua/standard/time/clock/continuation.lua#L127) | Read the source and destination of a recorded stage change. | Use a recorded event to look up both stages of the transition. |

### Deadlines

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.Duration(name, spec)`](../libs/strata/lua/standard/time/scheduling/duration.lua#L9) | Give each subject a renewable deadline measured against clock occurrences. | Bind the deadline to the clock boundary that advances it. |
| [`Std.Schedule(name, spec)`](../libs/strata/lua/standard/time/scheduling/schedule.lua#L86) | Arm a delayed or recurring event on a clock or another declared signal. | Select the signal that drives the schedule and the work due on each firing. |
| [`Std.Expiration(name, spec)`](../libs/strata/lua/standard/time/scheduling/expiration.lua#L47) | Apply expiry to registrations that predate a boundary, protecting fresh renewals. | Choose the expiry boundary and which registrations are subject to it. |

## Choices

**`Std.Choices`** · Filter candidates, select targets, confirm choices and retarget.

### Selection

#### Build and narrow a candidate pool

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.All(source, condition)`](../libs/strata/lua/standard/selection/questions.lua#L23) | Check whether every member qualifies, including when the population is empty. | Use `Std.All(Enemy, attacked)` to test every current enemy against the same condition. |
| [`Std.Any(source, ...)`](../libs/strata/lua/standard/selection/questions.lua#L14) | Check whether at least one member qualifies. | Use `Std.Any(Enemy, Structure)` to ask whether there is an opposing structure. |
| [`Std.Count(source, ...)`](../libs/strata/lua/standard/selection/questions.lua#L27) | Count matching members in the chosen population. | Use `Std.Count(Enemy, attacked)` for the number of attackers. Repeated attacks by one enemy count once. |
| [`Std.Did(source, ...)`](../libs/strata/lua/standard/selection/questions.lua#L34) | Test whether a live member performed an event or use that event as a filter condition. | Use `Std.Did(Enemy, Attack, Turn.this)` for a boolean or `Std.Did(Attack, Turn.this)` to narrow a population. |
| [`Std.None(source, ...)`](../libs/strata/lua/standard/selection/questions.lua#L19) | Check whether zero members qualify. | Use `Std.None(Enemy, Structure)` to require that no opposing structure remains. |
| [`Std.Without(test)`](../libs/strata/lua/standard/selection/criterion.lua#L24) | Exclude members satisfying a concept, relationship or history condition. | Use `Std.Filter(Enemy, Std.Without(attacked))` to find enemies who have yet to attack. |
| [`Std.Filter(source, ...)`](../libs/strata/lua/standard/selection/world.lua#L47) | Find live instances of a concept, relation or named selection. | Use `Std.Filter(Enemy, Structure)` to keep structures among the acting player’s enemies. |
| [`Std.Select(reference, spec)`](../libs/strata/lua/standard/selection.lua#L121) | Build a typed selection from existing concepts and relationships. | Pass the selection reference and the concept or relationship constraints. |
| [`Std.SelectionSelector(name, spec)`](../libs/strata/lua/standard/selection.lua#L43) | Define a candidate query constrained by a concept and optional relationship. | Name the candidate query and supply the source of eligible subjects. |
| [`Std.SelectionFilter(name, from, filters)`](../libs/strata/lua/standard/selection/filter.lua#L128) | Derive an ordered candidate list and a matching one-subject test from the same filters. | Start from a concept, relation or ordered selection and name the checks shared by listing and testing. |
| [`Std.SelectionCandidates(selector, origin, source, item)`](../libs/strata/lua/standard/selection.lua#L18) | Ask a selector for its current candidates using the supplied context. | Supply the selector and the current origin, source and item expressions. |
| [`Std.SelectionFrom(selector, prompt, spec)`](../libs/strata/lua/standard/selection/calls.lua#L77) | Turn a selector into a choice request with its prompt and options. | Reuse a selector as the source of a prompted choice. |
| [`Std.SelectionCompile(graph, policy)`](../libs/strata/lua/standard/selection/calls.lua#L153) | Link declared choices to the policy that governs their use at resolution. | Provide the linked graph and the policy used when resolving choices. |

#### Ask a player

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.SelectionPick(prompt, items, chooser)`](../libs/strata/lua/standard/selection/prompts.lua#L20) | Ask the chooser to pick a member of a supplied list. | Use inside a rule when the candidate list and chooser are already available. |
| [`Std.SelectionChoose(name, spec)`](../libs/strata/lua/standard/selection.lua#L76) | Run a choice with a declared fallback when the proposed selection becomes unavailable. | Name the decision and specify how the rule continues after invalidation. |
| [`Std.SelectionRequireOne(key, spec)`](../libs/strata/lua/standard/selection/entities.lua#L43) | Bind one validated choice to a local name or refuse if none can be made. | Give the required result a local key for use in subsequent steps. |
| [`Std.SelectionConfirm(name, chooser, key, available)`](../libs/strata/lua/standard/selection.lua#L28) | Convert an optional response into a boolean answer. | Supply the chooser and availability condition when a yes or no answer suffices. |
| [`Std.SelectionMay(prompt, steps, chooser)`](../libs/strata/lua/standard/selection/prompts.lua#L25) | Offer the chooser the option to run a sequence of effects. | Wrap the steps that run only when the chooser accepts. |
| [`Std.SelectionOptions(prompt, options, chooser)`](../libs/strata/lua/standard/selection/prompts.lua#L32) | Present named alternatives and run the branch that was chosen. | Associate each named option with the steps that implement it. |

### Targets

#### Declare target roles

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.DefineTargets(spec)`](../libs/strata/lua/standard/targets.lua#L157) | Build one target plan for declaration, admission, later validation and inspection. | Supply the target specification shared by declaration and revalidation. |
| [`Std.TargetsBind(name, selector, options)`](../libs/strata/lua/standard/targets.lua#L17) | Name a target role and associate it with a selector and its options. | Pair a role name with a selector and its selection options. |
| [`Std.TargetsRefinement(name, spec)`](../libs/strata/lua/standard/targets/refinement.lua#L27) | Choose between two filters for the same target under a condition. | Supply the condition that selects the narrower or alternative filter. |
| [`Std.TargetsLink(scope, item, selectors, refinements)`](../libs/strata/lua/standard/targets.lua#L50) | Connect a target to its selector, earlier bindings and applicable refinements. | Use during assembly to resolve a role against earlier bindings in its scope. |
| [`Std.TargetsInstances(reserved)`](../libs/strata/lua/standard/targets/instances.lua#L71) | Allocate distinct input names for repeated uses of a fragment and preserve their references. | Provide reserved names before composing multiple uses of a targeting fragment. |
| [`Std.TargetsAction(name, domains, contract)`](../libs/strata/lua/standard/targets/domain.lua#L62) | Define the finite input domains of an action, including choices that depend on earlier ones. | Declare finite domains in dependency order and attach the input contract. |
| [`Std.TargetsCommand(graph, action, spec)`](../libs/strata/lua/standard/targets/command.lua#L27) | Build a standalone targeted command from the target plan and game policy. | Combine a linked graph, targeted action and command policy for host submission. |
| [`Std.TargetsExecute(action, spec)`](../libs/strata/lua/standard/targets/completion.lua#L32) | Compile checks and effects for synchronous execution with declared input domains. | Bind the action to synchronous execution when no pending work is required. |
| [`Std.TargetsPossible(action, question, fixed)`](../libs/strata/lua/standard/targets/completion.lua#L100) | Ask whether any completion of fixed inputs can pass admission or full execution. | Fix known arguments and choose whether to test admission or complete execution. |

#### Offer, check and submit

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.TargetsOffers(session, actor, actions, present)`](../libs/strata/lua/standard/targets/request.lua#L94) | Prepare declared public actions for presentation to a particular actor. | Ask the session for public actions available to a particular actor. |
| [`Std.TargetsDiscover(session, actor, inputs, offer)`](../libs/strata/lua/standard/targets/request.lua#L142) | Derive an offer from the action’s input domains and the actual command’s behavior. | Supply a session, actor and input domains to derive one offer. |
| [`Std.TargetsCandidate(session, actor, record, base, spec)`](../libs/strata/lua/standard/targets/request.lua#L122) | Build a candidate that can be expanded into choices, tested or played. | Build from an actor’s session, action record and initial arguments. |
| [`Std.TargetsChoices(session, actor, record, base, bindings)`](../libs/strata/lua/standard/targets/request.lua#L55) | Find the available continuations of a partial set of target choices. | Pass the choices made so far to find the next available bindings. |
| [`Std.TargetsRequest(session, actor, record, base, bindings)`](../libs/strata/lua/standard/targets/request.lua#L30) | Pack named choices into the route and arguments required by the game. | Convert the actor’s bindings into a request before submission. |
| [`Std.TargetsCheck(session, actor, record, base, bindings)`](../libs/strata/lua/standard/targets/request.lua#L80) | Probe the eligibility of a proposed set of bindings without submitting it. | Use the session to test one set of inputs without committing it. |
| [`Std.TargetsProject(session, actor, record, base, proposals)`](../libs/strata/lua/standard/targets/request.lua#L66) | Evaluate a batch of target proposals for a view. | Pass multiple proposals in one session call when building a view. |
| [`Std.TargetsSubmit(session, actor, record, base, bindings)`](../libs/strata/lua/standard/targets/request.lua#L86) | Submit the selected route and arguments to the authoritative session. | Use only at commitment, with the acting participant and chosen bindings. |

#### Review and change targets

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.TargetsInspect(session, schema, work, describe)`](../libs/strata/lua/standard/targets/request.lua#L154) | Read and label the targets recorded on a work item. | Give the session the targeting schema and the work identity to inspect. |
| [`Std.DefineSelectionRetarget(reference, spec)`](../libs/strata/lua/standard/selection/retarget.lua#L116) | Define when a pending selection may change and how to revalidate it. | Declare a retargeting operation and its eligibility policy for the selection. |
| [`Std.SelectionRetargetChanges(s, actor, reference, occurrence)`](../libs/strata/lua/standard/selection/retarget.lua#L144) | Recover the ordered changes to a selection for a specific occurrence. | Use an actor’s session view and the occurrence to trace prior selections. |

## Costs

**`Std.Costs`** · Declare actions, link costs, reserve resources and inspect payment receipts.

### Declaration

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.DefineDeclaration(name, spec)`](../libs/strata/lua/standard/declaration.lua#L130) | Build a request to perform an action using a timing profile and its admission requirements. | Supply the action, timing profile and requirements for requesting play. |
| [`Std.DeclarationLibrary()`](../libs/strata/lua/standard/declaration/evidence.lua#L17) | Install shared records and queries for tracking requests through commitment. | Include in the rulebook when declarations need shared tracking records. |
| [`Std.DeclarationLinkCosts(scope, spec, types)`](../libs/strata/lua/standard/declaration/methods.lua#L18) | Link alternative payment methods to the same action and work arguments. | Bind payment methods to the declaration’s argument scope before compilation. |
| [`Std.DeclarationInstall(name, spec)`](../libs/strata/lua/standard/declaration.lua#L114) | Install the request and commitment policy for the named play. | Supply the named declaration’s request and commitment policies together. |
| [`Std.DeclarationRoute(name, spec)`](../libs/strata/lua/standard/declaration.lua#L120) | Give the host a command and an eligibility query with identical requirements. | Use when both the command and its eligibility check must share one contract. |
| [`Std.DeclarationMembers(spec)`](../libs/strata/lua/standard/declaration/members.lua#L78) | Derive commands and viewer choices from the same live member records. | Provide the live membership source used to derive commands and visible choices. |
| [`Std.DeclarationPublish(records, key, row, identity)`](../libs/strata/lua/standard/declaration/methods.lua#L89) | Store one declaration’s identifying information under a unique catalog key. | Supply the catalog key, declaration row and identity during assembly. |
| [`Std.DeclarationCommit(spec)`](../libs/strata/lua/standard/declaration.lua#L84) | Coordinate payment, continued eligibility, targeting and the handoff to work. | Compose at the point where a request must become executable work. |
| [`Std.DeclarationInspect(s, actor, field, key)`](../libs/strata/lua/standard/declaration/evidence.lua#L40) | Follow a request before work exists or after the originating entity has gone. | Read from a session using the actor and the request’s recorded field and key. |
| [`Std.DeclarationOutcome(session, actor, work)`](../libs/strata/lua/standard/declaration/evidence.lua#L67) | Read the status, control and reported problems of the resulting work. | Give the session the actor and work identity after commitment. |

### Payment

#### Define a price

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.PaymentCost(label, spec)`](../libs/strata/lua/standard/payment.lua#L36) | Name a reusable cost and specify the instrument used to pay it. | Provide a label and instrument specification for a reusable cost term. |
| [`Std.PaymentResource(spec)`](../libs/strata/lua/standard/payment/costs/instruments.lua#L36) | Turn a balance into a term with an affordability check and a debit. | Bind the resource balance and the operation that debits it. |
| [`Std.PaymentSelection(spec)`](../libs/strata/lua/standard/payment/costs/instruments.lua#L40) | Pay by choosing eligible subjects, optionally retaining a chosen subject for later use. | Supply the selector and decide whether later effects need the chosen subject. |
| [`Std.PaymentOperation(spec)`](../libs/strata/lua/standard/payment/costs/instruments.lua#L53) | Use a checked operation as a payment term that can be required or waived. | Provide the operation and specify when the term can be waived. |
| [`Std.PaymentPricing(name, spec)`](../libs/strata/lua/standard/payment.lua#L32) | Calculate a bill from its base terms and applicable adjustments. | Supply base terms and adjustments before asking for the final price. |
| [`Std.PaymentLink(scope, terms, types, reader, method)`](../libs/strata/lua/standard/payment/costs/bindings.lua#L35) | Resolve named terms in the caller’s scope and keep each use separately identifiable. | Resolve each term in its caller’s scope when assembling a payment method. |
| [`Std.PaymentLibrary(methods, extension)`](../libs/strata/lua/standard/payment/library.lua#L9) | Share debit procedures and receipt formats across payment methods. | Combine the supported payment methods and any extension into one library. |

#### Choose and settle

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.PaymentAll(spec)`](../libs/strata/lua/standard/payment/settlement/plan.lua#L108) | Require every term of a payment and freeze its choices before making any debit. | Compose terms together when every obligation must be satisfied. |
| [`Std.PaymentAny(name, spec)`](../libs/strata/lua/standard/payment/consent/alternatives.lua#L104) | Offer alternative plans and spend only through the selected one. | Name the alternative plans and supply the selection policy. |
| [`Std.PaymentOffers(types)`](../libs/strata/lua/standard/payment/offers/declaration.lua#L61) | Build named payment offers for effects that ask for payment during resolution. | Pass the supported types when preparing an in-effect payment choice. |
| [`Std.PaymentResolution(reference, spec)`](../libs/strata/lua/standard/payment/consent/resolution.lua#L72) | Run a payment decision inside an ability and recheck live terms after waiting for input. | Bind a payment decision to the effect that resumes after input. |
| [`Std.PaymentObligation(name, spec)`](../libs/strata/lua/standard/obligation/commitment.lua#L74) | Track an unpaid commitment and its hold until payment or release. | Declare the hold and the conditions under which it is paid or released. |
| [`Std.PaymentReversal(name, spec)`](../libs/strata/lua/standard/payment/settlement/reversal.lua#L58) | Check a receipt and compensate all its debits in reverse order as one transaction. | Supply the reversal policy and use the original receipt to identify debits. |

#### Use results and receipts

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.PaymentPresent(value)`](../libs/strata/lua/standard/payment/selection/products.lua#L8) | Test whether an optional selection produced a reference. | Test the optional product before a later step attempts to use it. |
| [`Std.PaymentProduct(value)`](../libs/strata/lua/standard/payment/selection/products.lua#L12) | Require the selected payment product when a later effect needs it. | Use when the next step requires a definite reference from the payment. |
| [`Std.PaymentProducts(session, work, contract)`](../libs/strata/lua/standard/payment/selection/products.lua#L79) | Recover what the original payment supplied to a pending or historical work item. | Read from a session with the work identity and its product contract. |
| [`Std.PaymentEvents(operation)`](../libs/strata/lua/standard/payment/settlement/receipts.lua#L12) | Derive the payment and adjustment event names for a payment instrument. | Pass the instrument’s operation to obtain event names for observers. |
| [`Std.PaymentInspect(s, actor, id)`](../libs/strata/lua/standard/payment/settlement/receipts.lua#L176) | Read a payment receipt and its linked expenditure evidence. | Query the session with the viewing actor and receipt ID. |
| [`Std.PaymentInspectObligation(s, actor, name, receipt)`](../libs/strata/lua/standard/obligation/evidence.lua#L35) | Follow changes, transfers and debits from the original obligation. | Supply the obligation name and receipt to follow the original commitment. |
| [`Std.PaymentInspectResolution(s, actor, work, ordinal)`](../libs/strata/lua/standard/payment/consent/resolution.lua#L111) | Read a specific payment decision by work item and ordinal. | Select one payment decision by work identity and ordinal in the actor’s view. |
| [`Std.PaymentInspectStep(s, actor, step)`](../libs/strata/lua/standard/payment/consent/resolution.lua#L117) | Find the payment decision associated with one execution step. | Start from a recorded execution step when the receipt ID is unknown. |

## Execution

**`Std.Execution`** · Order pending work, run programs, copy actions and resolve queues or stacks.

### Order and inspect pending work

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.Queue(name, spec)`](../libs/strata/lua/standard/prefabs.lua#L34) | Resolve pending items in first-in, first-out order under the chosen policy. | Declare a named work list when the earliest entry must resolve first. |
| [`Std.Stack(name, spec)`](../libs/strata/lua/standard/prefabs.lua#L12) | Resolve the most recently added work first under the chosen policy. | Declare a named work list when the most recent entry must resolve first. |
| [`Std.DefinePending(name, spec)`](../libs/strata/lua/standard/pending.lua#L60) | Define a view of pending work, its ordering and who can respond. | Specify which work is visible, how it is ordered and who can respond. |
| [`Std.PendingBind(view, name)`](../libs/strata/lua/standard/pending.lua#L39) | Attach callable queries to the names and order recorded by a pending view. | Use the prepared view and its name to obtain callable queries. |
| [`Std.PendingInclude(game, view)`](../libs/strata/lua/standard/pending.lua#L29) | Add a pending view to a game while checking for conflicting installations. | Install the pending view in the consuming rulebook before exposing it. |
| [`Std.PendingItems(session, actor, view)`](../libs/strata/lua/standard/pending.lua#L73) | Read the pending entries available through an actor’s view. | Ask a session for the entries visible to an actor in the selected view. |
| [`Std.PendingDomain(concept, spec)`](../libs/strata/lua/standard/selection/pending.lua#L119) | Define which pending items may be selected using their stored bindings. | Declare which stored bindings make pending work eligible for selection. |
| [`Std.PendingBinding(session, actor, domain, work, through)`](../libs/strata/lua/standard/pending.lua#L14) | Look up a work item’s binding for an actor, optionally through an earlier point. | Supply the actor, domain and work, with a historical cutoff if needed. |
| [`Std.PendingController(options)`](../libs/strata/lua/standard/selection/pending.lua#L17) | Build a controller filter for selecting pending work. | Add a controller constraint to the pending selection options. |
| [`Std.PendingInterventions(domain, spec)`](../libs/strata/lua/standard/pending/interventions.lua#L63) | Give a resolving occurrence checked operations on selected pending work. | Bind permitted interventions to the pending domain used by the resolver. |

### Compose effects

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.DefineProgram(name, fragments)`](../libs/strata/lua/standard/program.lua#L111) | Assemble editable effects from permitted fragments with separate locals for each invocation. | List the fragments that may participate in the named effect program. |
| [`Std.ProgramChanges(session, actor, name, work)`](../libs/strata/lua/standard/program.lua#L140) | Read the changes made to a program on one work item. | Query a session with the actor, program name and individual work item. |
| [`Std.ProgramCompletion(effect)`](../libs/strata/lua/standard/program.lua#L11) | Check whether the effect completed within the current invocation. | Use as a condition inside the invocation that ran the effect. |

### Timing

#### Set timing and admission

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.DefineTiming(spec)`](../libs/strata/lua/standard/timing.lua#L58) | Specify how an effect becomes active and how it executes. | Declare the timing profile before linking operations to it. |
| [`Std.TimingLibrary(profiles)`](../libs/strata/lua/standard/timing.lua#L124) | Install shared timing checks and records for the declared profiles. | Compose shared timing support from the profiles used by the rulebook. |
| [`Std.TimingAllowed(name, ...)`](../libs/strata/lua/standard/timing.lua#L65) | Ask whether a named timing profile permits the proposed arguments. | Pass a profile name and the proposed arguments inside an eligibility test. |
| [`Std.TimingRequest(name, profiles, key, work)`](../libs/strata/lua/standard/timing.lua#L159) | Request work through a profile activated by an explicit request. | Supply the request key and associated work for an explicit activation. |
| [`Std.TimingAdmit(profile, spec)`](../libs/strata/lua/standard/timing.lua#L151) | Admit pending work using the selected profile’s execution policy. | Select the profile and specify how admitted work enters execution. |
| [`Std.TimingOperation(name, spec)`](../libs/strata/lua/standard/timing/execution/operation.lua#L25) | Build an operation with one target plan, argument layout and execution gate. | Declare the target plan and execution gate on the same operation. |
| [`Std.TimingTransfer(spec)`](../libs/strata/lua/standard/timing/pending/transfer.lua#L5) | Authorize a change of control, choice authority or both for a particular pending decision. | State which authority may change hands for the pending decision. |
| [`Std.TimingCopies(name, policy)`](../libs/strata/lua/standard/timing.lua#L147) | Define how copied work is processed under the copy policy. | Specify what a copy inherits and how the copy enters play. |

#### Capture and schedule reactions

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.TimingChannel(name, profile, spec)`](../libs/strata/lua/standard/timing/reactions/channel.lua#L28) | Define the payload and admission path for one kind of captured reaction. | Bind a capture payload and its admission policy to a timing profile. |
| [`Std.TimingEvents(name, book, spec)`](../libs/strata/lua/standard/timing.lua#L171) | Connect event channels to their admission and ordering behavior. | Connect event channels to the book that supplies their ordering rules. |
| [`Std.TimingScheduler(name, spec)`](../libs/strata/lua/standard/timing.lua#L196) | Coordinate when captured reactions are admitted and in what order. | Supply a profile and the policy for ordering captured responses. |
| [`Std.TimingCapture(item)`](../libs/strata/lua/standard/timing/reactions/capture.lua#L17) | Find the reaction capture associated with a work item. | Use a work item as the starting point for locating its capture. |
| [`Std.TimingLapse(receipt)`](../libs/strata/lua/standard/timing/reactions/capture.lua#L13) | Close a captured opportunity without creating work. | Supply the capture receipt when an earned opportunity ends unused. |
| [`Std.TimingActivation(work)`](../libs/strata/lua/standard/timing/reactions/evidence.lua#L9) | Find the activation associated with a specific work identity. | Pass the work identity when a rule needs its activation occurrence. |
| [`Std.TimingEarning(work)`](../libs/strata/lua/standard/timing/reactions/evidence.lua#L15) | Find the occurrence that earned an opportunity to act. | Pass the work identity to recover the earlier event that earned it. |
| [`Std.TimingSource(name, declaration)`](../libs/strata/lua/standard/timing/reactions/evidence.lua#L21) | Build a query for the source of declared or earned work. | Give the source query a name and the declaration that owns the work. |

#### Maintain and transform

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.TimingSources(name, profile, spec)`](../libs/strata/lua/standard/timing.lua#L95) | List active sources with at least one applicable member. | Specify a profile and the membership test for active sources. |
| [`Std.TimingMembers(name, profile, spec)`](../libs/strata/lua/standard/timing.lua#L96) | List the individual members contributing a maintained effect. | Select the profile whose individual contributions the rule needs. |
| [`Std.TimingReplacements(name, policy)`](../libs/strata/lua/standard/timing.lua#L99) | Apply replacement rules supplied by live members and track accepted uses. | Supply the policy for applying replacements from eligible live members. |
| [`Std.TimingRemaining(session, member, info)`](../libs/strata/lua/standard/timing/replacements.lua#L112) | Read the uses left on a limited replacement. | Read the session with the contributing member and its limit information. |
| [`Std.TimingTransform(name, profile, spec)`](../libs/strata/lua/standard/timing.lua#L103) | Arbitrate changes to a proposal using the designated chooser. | Declare which changes compete and who chooses among them. |

#### Resolve and explain

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.TimingResolve(spec)`](../libs/strata/lua/standard/timing/execution/resolution.lua#L68) | Build the steps for applying an effect and settling its outcome. | Supply effect and outcome handling when building a resolver body. |
| [`Std.TimingResolver(name, params, spec)`](../libs/strata/lua/standard/timing/execution/resolution.lua#L100) | Define a named resolver with an inspectable admission decision. | Name the resolver and give it a parameter contract and admission policy. |
| [`Std.TimingResolving(session)`](../libs/strata/lua/standard/timing.lua#L198) | Find the currently resolving work, excluding selection and ordering prompts. | Ask the session for active resolution when a prompt may be open. |
| [`Std.TimingInspect(session, actor, work)`](../libs/strata/lua/standard/timing/reactions/evidence.lua#L44) | Read timing evidence for a particular work item. | Use the viewing actor and work identity to follow timing evidence. |
| [`Std.TimingInspectAdmission(session, actor, query, work)`](../libs/strata/lua/standard/timing/execution/resolution.lua#L89) | Ask why a resolver can or cannot admit that work. | Supply the session, actor, resolver query and proposed work. |
| [`Std.TimingInspectCapture(s, actor, receipt)`](../libs/strata/lua/standard/timing/reactions/capture.lua#L37) | Trace a captured reaction through admission, lapse or a stopped schedule. | Start from a receipt to inspect the captured opportunity in an actor’s view. |

## Intervention

**`Std.Intervention`** · Watch occurrences, dispatch reactions, replace, prevent or veto proposed changes.

### Register and expire behavior

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.BindingsLibrary(default)`](../libs/strata/lua/standard/watch.lua#L50) | Install the shared storage and operations for temporary behavior registrations. | Include once with the default policy for temporary registrations. |
| [`Std.BindingsAssign(spec)`](../libs/strata/lua/standard/watch.lua#L45) | Register a behavior with a subject, origin, scope and optional use limit. | Provide the target, origin and lifetime when registering behavior in a rule. |
| [`Std.BindingsApplies(binding, kind, target)`](../libs/strata/lua/standard/watch.lua#L104) | Check whether a given registration applies to this kind of event and target. | Use in a condition when the registration is already known. |
| [`Std.BindingsMatch(kind, target, key)`](../libs/strata/lua/standard/watch.lua#L99) | Find registrations matching a kind and target for later processing. | Supply the kind, target and any key when selecting registrations. |
| [`Std.BindingsListen(name, event, kind, target, respond, where)`](../libs/strata/lua/standard/watch.lua#L118) | Respond to matching registrations when the chosen event occurs. | Connect an event to its target, response and optional eligibility test. |
| [`Std.BindingsConsume(binding)`](../libs/strata/lua/standard/watch.lua#L109) | Spend a use of a registration. | Insert after selecting the registration whose use should be spent. |
| [`Std.BindingsRelease(item)`](../libs/strata/lua/standard/watch.lua#L95) | Release registrations associated with the specified item. | Supply the associated item when its registrations must end together. |
| [`Std.BindingsExpireAt(name, event, scope, where, settled)`](../libs/strata/lua/standard/watch.lua#L87) | Expire matching registrations at a named event and scope. | Specify the boundary, scope and filter for registrations due to end. |
| [`Std.BindingsExpireSource(name, event, source, scope, where)`](../libs/strata/lua/standard/watch.lua#L91) | Expire registrations associated with a particular source at a boundary. | Include the source when only its registrations should end at the boundary. |

### React to an occurrence

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.On(spec)`](../libs/strata/lua/standard/timing/reactions/dispatch.lua#L90) | Capture matching reactions and settle their order before publishing queued work. | Supply the occurrence to observe and how matching responses enter the queue. |
| [`Std.ReactionsOrderPrompt(name)`](../libs/strata/lua/standard/timing/reactions/dispatch.lua#L28) | Derive the prompt used to order responses to a signal. | Pass the signal name when connecting ordering choices to a prompt. |
| [`Std.ReactionsSiblings(book, signals)`](../libs/strata/lua/standard/timing/reactions/dispatch.lua#L117) | Find related signals that must be considered together for reaction ordering. | Supply the assembled book and signals when deriving a shared ordering group. |
| [`Std.WatchSnapshot(name, spec)`](../libs/strata/lua/standard/watch/snapshot.lua#L7) | Freeze matching registrations in order for later use. | Declare the registration set to preserve before later effects can change it. |

### Change a proposal

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.Replacement(name, spec)`](../libs/strata/lua/standard/intervention/replacement.lua#L17) | Reconsider available replacements after each choice, using each registration at most once. | Provide the eligible replacements and how competing choices are made. |
| [`Std.Veto(name, spec)`](../libs/strata/lua/standard/intervention/veto.lua#L36) | Select a matching registration to block a proposal before it spends or writes. | Attach to the proposal boundary where rejection must precede mutation. |
| [`Std.DefinePrevention(name, spec)`](../libs/strata/lua/standard/prevention.lua#L63) | Reduce an incoming amount using ordered, finite prevention grants. | Specify the incoming amount and how eligible grants are ordered. |
| [`Std.PreventionOccurrence(name, spec)`](../libs/strata/lua/standard/prevention/occurrence.lua#L92) | Claim prevention once for an occurrence and apply it to every matching result. | Bind the claim to the occurrence when several results share one grant. |

## Consequences

**`Std.Consequences`** · Declare consequences and reconsider mandatory rules until the state settles.

### Settle mandatory effects

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.Consequence(spec)`](../libs/strata/lua/standard/settlement/consequence.lua#L9) | Declare which treatment applies to an affected subject and how to carry it out. | Specify the affected subject, triggering condition and mandatory treatment. |
| [`Std.DefineSettlement(name, input)`](../libs/strata/lua/standard/settlement/waves.lua#L46) | Reconsider mandatory effects in bounded waves until the state is stable. | Group the mandatory rules and supply the bounds for reconsideration. |
| [`Std.SettlementAffected(rule, subjects)`](../libs/strata/lua/standard/settlement/consequence.lua#L28) | Identify the subjects a rule should reconsider. | Pair the existing rule with the subjects to reconsider after a change. |
| [`Std.SettlementInspect(session, name, event)`](../libs/strata/lua/standard/settlement/waves.lua#L83) | Inspect the recorded settlement associated with a particular event. | Give the session the settlement name and event whose waves you need. |

### Close play

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.SettlementCancelPending()`](../libs/strata/lua/standard/settlement/waves.lua#L103) | Terminate all remaining pending work. | Add to terminal steps when queued work must be abandoned. |
| [`Std.SettlementTerminal(spec)`](../libs/strata/lua/standard/settlement/waves.lua#L107) | Finish abilities, cancel pending work and run terminal cleanup. | Supply the cleanup policy at the point that play ends. |

## Inspection

**`Std.Inspection`** · Read history, expose decisions to players and define takeback scopes.

### Ask about history

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.HistoryOccurrence(event, position)`](../libs/strata/lua/standard/history.lua#L45) | Read an occurrence’s arguments, associated work and field values at that point. | Pass the event and historical position to resolve its recorded fields. |
| [`Std.HistoryOccurred(record, subject, origin)`](../libs/strata/lua/standard/history.lua#L102) | Test whether a matching event occurred for a subject within an interval. | Use a history record and subject, optionally narrowing by origin. |
| [`Std.HistoryQuery(name, params, spec)`](../libs/strata/lua/standard/history.lua#L92) | Define a typed question over recorded events, including supported aggregate calculations. | Supply a signature and define which events and interval to examine. |
| [`Std.HistoryCurrent(first)`](../libs/strata/lua/standard/history.lua#L37) | Select the open interval since the latest opening event. | Bind the opening event when a query spans the current interval. |
| [`Std.HistoryPrevious(first, last, openingKey)`](../libs/strata/lua/standard/history.lua#L29) | Select the most recently completed interval between two boundary events. | Specify both boundaries and the opening key for a completed interval. |
| [`Std.HistoryInterval(start, stop)`](../libs/strata/lua/standard/history.lua#L33) | Specify the start and end of a historical interval explicitly. | Use explicit start and stop positions when both are already known. |
| [`Std.HistoryCopyAt(position, source, destination, keys)`](../libs/strata/lua/standard/history.lua#L20) | Copy selected field values as they stood at an earlier position. | Select the earlier position, both subjects and the fields to restore. |
| [`Std.HistoryRepeatLatest(names)`](../libs/strata/lua/standard/history.lua#L9) | Repeat the latest eligible completion among the supplied operation names. | List only the operation names eligible for repetition by this rule. |

### Compare and revisit

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.HistoryKey(name, spec)`](../libs/strata/lua/standard/history/observation.lua#L53) | Build a consistent comparison key from declared observations. | Declare the observations that determine whether positions are equivalent. |
| [`Std.HistoryVisits(name, spec)`](../libs/strata/lua/standard/history.lua#L96) | Count visits to an observed state using the declared comparison rules. | Supply the comparison policy and the history to count against it. |
| [`Std.TakebackScope(name, spec)`](../libs/strata/lua/standard/takeback.lua#L25) | Define which facts and state changes a takeback is permitted to undo. | Define the boundary that a permitted takeback may cross. |

### Present a player’s view

| Call | Purpose | Authoring access |
| --- | --- | --- |
| [`Std.Route(command)`](../libs/strata/lua/viewer/route.lua#L81) | Map a command’s public arguments to the choices a player can see and submit. | Pass the public command when preparing its player-facing input route. |
| [`Std.ViewLocator(fields)`](../libs/strata/lua/viewer/view.lua#L9) | Locate a displayed option using its public keys or command route. | Choose the public fields that identify one option within the view. |
| [`Std.ViewIncoming(session, actor, query, groups)`](../libs/strata/lua/viewer/view.lua#L31) | Index incoming relationships from the permitted groups of sources and targets. | Supply an actor’s session view and the groups whose links may be visible. |
| [`Std.ViewFacts(key, event, describe, translate)`](../libs/strata/lua/viewer/view.lua#L77) | Project selected event fields into a viewer’s history. | Select an event and specify how to describe and translate exposed fields. |
| [`Std.ViewHistory(route, references, key, event, extend)`](../libs/strata/lua/viewer/view.lua#L84) | Present command history through its public route and translate exposed references. | Associate a public route with the references and events it can display. |
| [`Std.ViewReceipts(surface)`](../libs/strata/lua/viewer/receipts.lua#L88) | Collect the execution evidence made visible to the submitting viewer. | Pass the viewer’s inspection surface to obtain visible submission evidence. |
| [`Std.ViewPacketMembers(surface, state, opening, nested)`](../libs/strata/lua/viewer/receipts.lua#L108) | List visible occurrences belonging to an undertaking, optionally including nested work. | Provide the view state and opening occurrence. Select whether to include nested work. |
| [`Std.ViewConsequences(surface, state, occurrence)`](../libs/strata/lua/viewer/receipts.lua#L97) | Follow visible causal links from a particular occurrence to its consequences. | Pass the view state and cause occurrence to follow visible results. |
