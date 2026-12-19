# Declarative authoring and project design

[Current direction](README.md) · [Goals and values](goals.md) · [Working API examples](../docs/authoring.md)

**A developer should be able to open a game, recognize the things they designed, and change one of them where it is described.** Following a name should explain how it works. Following a play should explain what happened in the same vocabulary.

This manual sets the standard for designing and reviewing QNTK's authoring experience. It applies to someone making their first piece, someone building a game's rulebook and someone extending the toolkit. One person may do all three in an afternoon.

## Contents

| If you want to… | Start here |
| --- | --- |
| Understand what belongs in a declaration | [1. Read a complete card](#1-read-a-complete-card) |
| Decide where a change belongs | [2. Arrange a game project](#2-arrange-a-game-project) |
| Find a tool and understand its contract | [3. Follow a name](#3-follow-a-name) |
| Combine existing tools or make a new one | [4. Work at the right level](#4-work-at-the-right-level) |
| Build a reusable tool yourself | [5. Define a tool](#5-define-a-tool) |
| Decide what the framework can infer | [6. Preserve meaning](#6-preserve-meaning) |
| Connect rules, controls, presentation and saves | [7. Assemble an application](#7-assemble-an-application) |
| Trace a choice or diagnose a mistake | [8. Follow a play](#8-follow-a-play) |
| Evaluate a proposed API or project layout | [9. Review the experience](#9-review-the-experience) |

**How to read the examples.** Quali is a separate game and supplies the design reference. The chess example and the runnable Lua exercise use QNTK. Examples marked *design sketch* illustrate a desired capability. [Evidence](evidence.md) records the cases verified so far and [work](work.md) tracks the open ones.

## 1. Read a complete card

**Keep the decisions that describe one thing together.** A reader should be able to explain the object before opening any of the machinery that runs it.

Here is Giant Scorpion from the Quali-on-Strata roster, with its library imports and the surrounding roster reduced to one card.

```lua
local P = require("games.quali.definitions.library")
local Card, Ability = P.Print, P.Ability
local Timing, Cost = P.Timing, P.Cost
local Attack, Seeking = P.Chain.Attack, P.Modifier.Seeking

return {
    GiantScorpion = Card.Agent {
        id = "c00000037",
        name = "Giant Scorpion",
        set = "J2", rarity = "R", affiliations = {"White", "Red"},
        chi = 6, hp = 4,
        awareness = {
            { 0, 1 },
            {-1, 2 }, { 0, 2 }, { 1, 2 },
        },
        abilities = {
            Ability.Deploy { costs = { Cost.Aura(14) } },
            {
                name = "Seeking Attack [3]",
                timing = Timing.Swift,
                costs = { Cost.Exert() },
                chain = { Attack(3, Seeking) },
            },
        },
    },
}
```

Read it from the outside in. The card has two abilities. Deploy is already complete except for the price this printing gives it. The second ability lives entirely on this card. Swift and Exert belong to that ability. Seeking belongs to the Attack inside it. The shape of the declaration tells you which part owns each decision.

The distinction that makes this possible is **capability and designation**. The definition of Attack establishes what an attack can do, which arguments it accepts and how it delegates a strike. Giant Scorpion designates one use with magnitude 3 and Seeking. The card author has finished the job.

**Try one edit.** Change only `Attack(3, Seeking)` to `Attack(3)`. Leave the printed title alone for this test. Under Quali's targeting rules, an otherwise eligible Aerial, non-Spectral target in range drops out. The price, timing, magnitude and Attack classification stay intact. A text checker can flag the stale title. The title has no power to put Seeking back.

## 2. Arrange a game project

**Organize the project around the questions a game developer asks.** Start small. Split a module when it acquires a distinct responsibility or becomes difficult to navigate. Several related definitions can share a file.

Here is one possible layout for a growing game. These names are conventions. The [chess example](../examples/chess/README.md) keeps its small vocabulary in `chess.lua` and its piece declarations in `data/pieces.lua`.

```text
my-game/
├── main.lua                  start the application
├── game.lua                  select rules, participants and save policy
├── definitions/
│   ├── library.lua           enter the game's public vocabulary
│   ├── concepts/             kinds of things, properties and relationships
│   ├── actions/              operations and their results
│   ├── conditions/           questions the rules can ask
│   ├── modifiers/            permitted changes to behavior
│   ├── compositions/         reusable sequences and whole abilities
│   └── rules/                timing, targeting and interactions
├── content/                  particular cards, characters, items and scenarios
├── ui/                       components, layouts, styles and motion
├── assets/                   art, sound and other resources
└── tests/                    examples and checks beside their game
```

Keep the game in its own project against a [tested SDK checkout](../docs/development.md#using-a-tested-checkout). A small game can omit entire directories. A larger game can group related definitions by subject, such as combat or movement. Keep a clear entry point into each group and a short note explaining its responsibility.

| I want to change… | Open… | What else should change? |
| --- | --- | --- |
| One card's deployment cost | Its printing in content | Other cards keep their prices. |
| Which strikes accept Seeking | The modifier contract and the targeting policy it references | Every use receives the same compatibility check. |
| An ability shared by six cards | Its reusable composition | Each printing keeps its local choices. |
| A board's appearance or drag gesture | Its presentation or input binding | The same legal choices remain available. |
| How an older save is upgraded | The game's compatibility declaration and converter | The common storage and recovery procedure stays in place. |

Let each feature own its decisions. Put connections between independent features in the layer assembling them. A card should never import the board screen, and the board screen should never need a second implementation of targeting. When one content change requires updating a registry, a device handler and a history decoder by hand, trace the missing connection back to its owner.

## 3. Follow a name

**Give the game a public vocabulary that a reader can explore.** Quali's `games/quali/definitions/library.lua` groups related tools by purpose. A new author can browse `Ability`, `Chain`, `Timing`, `Cost`, `Modifier`, `Subject`, `Filter`, `Event` and `Query` before learning where any of them are implemented.

Follow `P.Chain.Attack` from the card. A useful definition lets a reader, an editor and the compiler answer the same questions.

| Question | Answer for Attack |
| --- | --- |
| What may I supply? | One magnitude or a compatible strike, followed by compatible modifiers in authored order. |
| What happens if I supply a number? | The numeric form supplies a targeted damage strike with that amount. |
| What does this contribute? | The enclosing ability belongs to the Attack family. A Cast can use the same strike without becoming an Attack. |
| Where does Seeking apply? | It refines an eligible target selector on this use. Subject type and independent restrictions survive. |
| What can later steps learn? | Follow the delegated operation to its result. A request for 3 damage establishes no amount actually dealt. |

The public definition should lead directly to the policy and delegated work. Provide names, signatures, defaults, compatible roles, result types, one small example and a useful explanation of invalid combinations. Use the same contracts for documentation, completion, inspection and admission wherever possible. A second hand-maintained list of legal combinations will drift.

Use a short positional call when its meaning is obvious, as in `Cost.Aura(14)`. Give independent decisions names, as in `timing`, `costs` and `chain`. Write ordered collections when order matters. A developer should be able to tell what an omitted field means without reading a handler.

For the exact source paths and the expected inspection tree, see [Giant Scorpion in the Strata implementation guide](../libs/strata/engineering/goal/implementation-guide.md#3-giant-scorpion-is-the-reference-case).

## 4. Work at the right level

**Start with the smallest change that expresses the idea.** Authors should be free to move between these levels as a game grows. A one-off ability deserves the same checks, inspection and intervention as a named one.

| Level | What the author does | Example |
| --- | --- | --- |
| 1. Use | Pick a complete behavior from the library. | Use Deploy on a new card. |
| 2. Customize | Supply the parts that vary here. | Set its cost to 14 Aura. |
| 3. Compose | Combine existing operations into a local behavior. | Give the second ability Swift timing, an Exert cost and an Attack with Seeking. |
| 4. Extract | Give a useful combination a name and expose the values that vary. | Share the attack across cards with different magnitudes. |
| 5. Extend the game | Define a new game concept using the same public tools. | Create a modifier with its own identity that reuses a targeting policy. |
| 6. Extend the toolkit | Demonstrate a missing general capability and put it in the responsible library. | Show that two independent uses cannot retain separate results through suspension. |

Before inventing a tool, try exchanging one part. Quali's Caustic Millipede uses `Attack(4, Seeking, Spark)`. It supplies a new magnitude and one more modifier. With `Attack(DrainTarget(2), Seeking)`, the author instead replaces the strike. It now delegates to life loss and life gain while remaining an Attack. A rule looking for attacks must still find it.

### Build a one-off ability

Suppose the designer wants *Predatory Strike*. It rewards the player only if this strike killed its target. An effect chain lets the author describe a relationship between actions even if no other card ever uses that combination.

*Design sketch in descriptive notation*

```text
Predatory Strike
    timing     Swift
    cost       Exert
    strike     Attack(3, Seeking)
    condition  this strike caused the death of its chosen target
    reward     if that condition holds, its acting player draws 2 cards
```

The word **this** carries the rule. A different attack might kill the same target later. A replacement might prevent the strike or redirect the damage. The chain needs the chosen subject and the actual consequence attributable to this use. A global “last target” or a check that the target is now dead would answer a different question. If the game has yet to define what counts as causing a death, the rulebook author must settle that first.

### Turn it into a reusable ability

*Design sketch.* Extract the whole declaration as `Ability.PredatoryStrike` and replace just the two variable quantities with named parameters. The first card uses `Ability.PredatoryStrike { magnitude = 3, reward = 2 }`. A second can supply a reward of 1.

Before accepting the refactor, play the original and extracted forms against the same positions. Compare eligible targets, cost, timing, the opportunity to intervene, the resulting draw and the explanation. Inspect the inner Attack and Seeking in both forms. Extraction may change where a default was supplied. It must preserve the individual operations a rule can address.

A new modifier may reuse Seeking's implementation while remaining a distinct concept. Conversely, Quali's former spelling `range` can explicitly alias Seeking. A rule that asks for Seeking and a rule that asks for a shared targeting capability have different meanings. Let the game decide which relationship it intends.

## 5. Define a tool

**The author building a vocabulary should have as direct a path as the author using it.** Give a tool a name, declare its accepted inputs and describe how to build its result. Use the existing composition machinery to apply it.

### Exercise · Move a scout

Save this example as `scout.lua` in a scratch directory. From the QNTK root, run `luajit /path/to/scout.lua` with the path you chose. Success is silent. It requires no window or saved game.

```lua
-- Apply two independent advances from the same starting cell.
local Q = require("qntk")
local P = Q.Parameter

local Move = Q.Action "Move" {}
local Advance = Move:define "Advance" {
    offset = P.offset,
    build = function(use, origin)
        return {origin[1] + use.offset[1], origin[2] + use.offset[2]}
    end,
}

local Piece = Q.Concept "Piece" {
    movement = P.many(Move.check),
}

local Scout = Piece "Scout" {
    movement = {
        Advance {offset = {0, 1}},
        Advance {offset = {-2, 1}},
    },
}

local cells = Move:compose(Scout, "movement", {3, 4})
assert(cells[1][1] == 3 and cells[1][2] == 5)
assert(cells[2][1] == 1 and cells[2][2] == 5)
```

The tool author defines Advance once. The piece author supplies two uses. Both start at (3, 4), so the destinations are (3, 5) and (1, 5). Change only the second offset to `{2, 1}`. The first result stays put and the second becomes (5, 5). Update the second assertion to check that prediction.

This exercise computes values during setup. A live game needs to evaluate the current position. Compare the [chess Advance builder](../examples/chess/rules/advance.lua), which constructs Strata expressions, with the [piece declarations](../examples/chess/data/pieces.lua), which supply the offsets and conditions. The [authoring reference](../docs/authoring.md#keep-the-argument-attached-to-its-use) explains how to bind values to executable instructions.

## 6. Preserve meaning

**Derive what follows from the declaration. Ask the author for decisions the declaration cannot settle.** The compiler must account for every input that could change the rules. It can consume the input, delegate it to a named owner or reject the combination with a reason.

| The author decides | The system can derive or verify |
| --- | --- |
| Parameter types, defaults and permitted combinations | Constructor checks, available fields, compatible choices and useful diagnostics. |
| Which definitions are used, in what roles and in what order | Each use's place in the composition, its arguments and the path back to its owner. |
| Whether a player chooses among alternatives | Candidate options from the declared alternatives and legal options from checked execution. |
| Which facts a condition reads and when it must hold | Dependencies where those reads are visible, and which changes require reconsideration. |
| What counts as success and which result a later step consumes | The matching occurrence and its actual result, including prevention or replacement. |
| Which facts each participant may see | The permitted view of choices, previews, explanations and history. |

### Three details that change the rule

**Constraints accumulate.** Attack may establish a targeting profile. A Drain strike may add a subject restriction. Seeking can refine the permitted range. The resulting selector must respect all three decisions. If a strike has no target to refine, the game must define a valid interpretation or reject the modifier.

**Values have a history.** Suppose an author sets a price of 3 plus a player-chosen X. The player chooses 2. The base price is 5, and a reduction of 1 leaves 4 to pay. A later instruction to look at X cards still uses 2. A rule that cares about the amount paid uses 4. Keep the quote, actual payment and selected input separately addressable. [The queued payment test](../tests/integration/inputs.lua) covers one form of this distinction.

**Time matters.** “Its controller when it died” captures a relationship at an occurrence. “That player's current HP” reads a value later. A mandatory rule may need to reconsider the previous owner after a departure. A deliberate skip, a target that became invalid and a missing argument each need their own treatment. Normalize once and preserve zero, false, omission, repetition and order.

### When the author writes prose

A future language tool should use the same contracts. Knowing what Draw accepts narrows the possible meanings of “draw two.” The game still supplies its words, aliases and conventions for an implied player. In “Whenever a Summon dies, if its controller has fewer than 5 HP, draw two cards,” resolve whose controller is meant, when HP is checked and who draws. Ask for a missing decision when the game gives no answer.

The result should enter the ordinary authoring and validation path. Test unfamiliar combinations and ambiguous text separately from known corpus entries. A plausible reading remains a suggestion until the system can account for the whole instruction.

## 7. Assemble an application

**Each library should feel familiar to an author who has learned another one.** Across the toolkit, start with a named definition, supply the local choices, compose by reference and inspect the result. Let each domain retain the distinctions it needs.

The [chess entry point](../examples/chess/main.lua) shows the intended scale of the application author's job.

```lua
local qntk = require("qntk")

qntk.run {
    game = require("game"),
    screen = require("ui.screen"),
    background = {.066,.14,.145},
}
```

The [game declaration](../examples/chess/game.lua) selects the rulebook, public surface, participants, active seat, ending, undo and save policy. The screen describes how to present and interact with that game. QNTK connects them through public interfaces. A test can open a headless match without mounting the screen.

| Domain | What the developer describes | What the developer can rely on |
| --- | --- | --- |
| Strata | Concepts, actions, timing and consequences | Validation, deterministic execution, rollback, history and replay. |
| Porta | Participants, controllers, disclosure and handoff | Each participant receives the choices and information authorized for that decision. |
| Forma | Components, layout, styling, gestures and motion | The mounted interface handles geometry, input and playback. |
| Memoria | Durable records, formats and grouping | Verified reads, generation checks, publication and recovery. |
| QNTK | The game, screen, lifecycle and optional save policy | Coordination across the selected libraries, including failure handling. |

A game defines how to interpret an old save. QNTK opens the old rulebook, invokes the declared conversion and prepares the converted match. Memoria verifies and publishes the new generation. A failed conversion leaves the original available. See [upgrading saved games](../docs/quickstart.md#upgrading-saved-games).

Keep the libraries independently usable. Keep the [QNTK Inspector](../inspector/README.md) optional too. An author should be able to select a mounted behavior, inspect its parameters and try a change without registering it a second time. A local tuning override belongs to that development session until the author deliberately chooses to keep it. The game must still run without the inspector.

## 8. Follow a play

**An author should be able to go from “why did that happen?” back to the exact declaration that caused it.** Start with the participant's choice, then follow the operation and its actual outcomes. A definition describes what can happen. An occurrence records what happened on one occasion.

### Worked example · Two routes to d4

The [headless rook variant](../tests/integration/movers.lua) adds two movement alternatives to an existing rook. This is the declaration excerpt from the fixture.

```lua
spec.relative = true
spec.chooseMovement = true
spec.movement = {
    Chess.Move.Travel {pattern=Chess.grid.orthogonal},
    Chess.Move.Advance {
        offset = {0, 2},
        jump = true,
        requires = Chess.OnStartingRank,
        grants = Chess.EnPassantVulnerability,
    },
    Chess.Move.Attack {pattern=Chess.grid.orthogonal},
}
```

From d2, both routes can reach d4. Travel uses the existing rook lines. Advance requires the starting rank and explicitly permits jumping over a blocker. A player choosing d4 on a clear board still has a decision to make.

| Follow the play | What to check |
| --- | --- |
| Offer | Both legal choices reach d4. A blocker removes the slide. Away from home the leap disappears. |
| Preview | The selected alternative is tried on a temporary branch. The live position, decision and save stay intact. |
| Commit | The chosen step belongs to this rook and this unit. A move exposing the king rolls back even if the step already ran. |
| Explain | The slide records `movement.1`. The leap records `movement.2` and grants the opposing pawn a reply on d3. Only the latter can explain the capture. |
| Recover | After reopening, the capture refers to the actual granting step. A different reply expires the grant. Undo restores the position and issues fresh permissions. |

The destination alone cannot tell you which move occurred. The list position identifies a use within its owner. The board unit identifies the individual rook. The event identifies this execution. Two identical calls can occupy different positions, and the same position can run more than once.

**Current boundary.** This variant uses the public selection API with an isolated save. Standard chess retains its usual moves. The chess route has one choice field, so a piece requiring separate movement and promotion decisions is rejected at assembly. [Case 13](evidence.md#overlapping-movement-choices) records the tests and limits.

### Make failures actionable

Locate an invalid combination as early as the necessary facts are available. A malformed definition can fail during construction. A legal target can become unavailable during play. Those failures need different explanations.

*Example diagnostic wording*

> **Giant Scorpion → second ability → Attack → Seeking**
>
> Seeking needs a target selector. This strike affects an area and exposes no target to refine. Choose a targeted strike or remove Seeking.

Give the author the object, the particular use, the violated requirement and the available correction. Preserve technical details for deeper inspection. Avoid making an author decode a graph index or journal offset to find the offending line. A player's explanation must respect visibility even when a trusted developer can inspect more.

To check the same principles outside chess, follow a [courier's suspended decision](../tests/integration/continuation.lua) through reopening or a [warehouse transfer](../tests/integration/transfer.lua) through preview, a late guard and recovery. These examples test whether a convenience remains useful when the game changes.

## 9. Review the experience

**Evaluate a new tool by what a developer can accomplish with it.** Give a second author an existing example and a small unfamiliar change. Watch where they have to leave the game's vocabulary.

1. **Find it.** Can they locate the object, follow a reference and discover valid inputs, defaults, results and restrictions from the definition?
2. **Change it.** Count the files touched and facts entered twice. Can they change a price, remove an option or reorder two uses without repairing unrelated wiring?
3. **Combine it.** Can they use an unfamiliar but valid combination, repeat a step and refer independently to its results? Does an incompatible combination explain why?
4. **Extract it.** Can they move local behavior into a reusable definition without rewriting the behavior or losing access to its parts?
5. **Play it.** Do the prompt, preview, input, final legality check and explanation agree? Try a rejected move, a replacement and a successful move with no visible effect.
6. **Recover it.** Can they undo, reopen and replay with the right history, fresh permissions and the original save protected on failure?
7. **Return to it.** Six months later, can they read the object as a whole, identify the owner of a rule and explain an outcome without reconstructing the application?

Record where the author got stuck and the smallest example that demonstrates why. For a game with a settled vocabulary, new content should rarely require a change to the engine. A short declaration can still hide a great deal of work. Count the decisions, duplicated information and maintenance the author inherits. Use [the chess benchmark](../docs/chess-benchmark.md) for a concrete comparison.

---

**What to remember.** A printing says what this card does. A definition explains what the named behavior means. A composition shows how the parts fit. The framework carries those decisions through play and recovery. When the next card needs a new combination of familiar parts, the author should be able to write the card and be done.

[Contents](#contents) · [Current priorities](work.md) · [Verification record](evidence.md)
