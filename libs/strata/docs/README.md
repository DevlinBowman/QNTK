# Strata documentation

[Project home](../README.md) · [A note from the author](authors-note.md) · [First command](start.md) · [Examples](../../../examples/strata/README.md) · [Troubleshooting](troubleshooting.md)

## Using Strata

In Strata, you describe a game by declaring its rules and the operations that use them. A **rulebook** collects those declarations. When your application opens a match, Strata checks and compiles the rulebook.

For example, a game can declare the conditions for equipping an item once. A player command and a card ability can call that same action. If you change the capacity of the equipment slot, the new limit applies to both callers when you open a match with the revised rulebook.

During play, Strata checks each command, enforces the constraints you declared and keeps a **queryable event history**. A later rule can refer to a particular action and inspect its outcome, even after other actions have changed the match.

[Learn how concepts, actions, abilities and events fit together](concepts.md#the-vocabulary-of-a-rulebook).

**New to Strata?** [Build the library and run a command](start.md), or [start with the native C API](native.md). You need only this project and the build tools for your chosen language.

## Who defines the behavior?

| Who | What they control |
| --- | --- |
| Game author | Defines the actions players can take, the conditions for each action and its consequences. |
| Strata | Evaluates those conditions, applies accepted changes and keeps a history of the match. A rejected input leaves the match unchanged. |
| Application developer | Connects players to the match, presents the available actions and decides how to respond to a refusal or a request for input. |

In the code examples, `submit`, `query` and `answer` are calls provided by Strata. Names such as `Move` and `TurnEnd` come from a particular game’s rulebook. The [standard library](standard.md) helps you build operations like these for your own game.

## Build your own game

[Targets, selections and spatial patterns](targets.md) walks through a complete two-choice command and the host calls to inspect and submit it.

[Symbolic definitions](symbols.md) shows how to declare typed inputs, reuse them in actions and find every linked reference to a definition.

The **[Authoring Handbook](handbook/README.md)** walks through translating a written rule into declarations, composing an ability from existing actions and testing the result. Use the [worked example](handbook/composition.md#write-an-ability-that-uses-an-earlier-event) to see how a rule combines a past event with the current state of the game.

[API map](handbook/map.md) · [Chapter index](handbook/README.md#chapter-index) · [A–Z subject index](handbook/index.md) · [Copy the design worksheet](handbook/worksheet.md)

## Find your way

| Your role | First step | Then try |
| --- | --- | --- |
| Game designer | [Translate a written rule](handbook/rules.md) | [Build an inventory with equipment and loans](standard.md) |
| Rulebook author | [Define an action and its requirements](rulebook.md#define-the-rules-once) | [Grant an exception to an occupancy rule](rulebook.md#add-a-permission-without-changing-move) |
| Ability author | [Use published operations](rulebook.md#write-an-ability-against-the-published-operations) | [Restrict what content can do](handbook/composition.md#decide-what-content-may-do) |
| Application developer | [Drive a session in Lua](lua.md) or [embed the C library](native.md) | [Connect a player](players.md) |
| Tester | [Inspect a refusal](decisions.md) | [Reproduce a turn from a checkpoint](start.md#resume-the-choice) |

## Answer a specific question

- **How do I define my own game?** Start with [a written rule](handbook/rules.md) and [a working implementation](handbook/turn.md).
- **Which operations can change the match?** See [operation kinds](concepts.md#choose-an-operation) and [catalog admission](api.md#catalog).
- **What prevents one item from being in two places?** See [membership fields](api.md#membership-fields) and [the inventory walkthrough](standard.md).
- **How do I pause, resume or inspect pending work?** See [session calls](lua.md#submit-and-answer) and [delayed costs and recovery](handbook/timing.md#draw-the-commit-boundaries).
- **Which identifiers can a player send?** See [player messages](players.md) and [identity and lifetime](concepts.md#keep-identifiers-separate).
- **How do I trace a chain of reactions?** See [actions, chains and grouped facts](rulebook.md#actions-chains-and-grouped-facts) and [history](lua.md#inspect-history).
- **Why was my action blocked?** Start with [failure symptoms](troubleshooting.md), then inspect [trusted diagnostics](decisions.md#trusted-diagnostics).
- **What does each instruction accept?** Use the [instruction reference](api.md#instructions), [Lua builders](../lua/author.lua) and [C declarations](../include/strata.h).

## Optional tutorials and examples

[Build a complete turn](handbook/turn.md) with Last Stone, then [explore its reachable positions](handbook/testing.md#explore-reachable-positions).

[Browse the examples](../../../examples/strata/README.md) for individual mechanics. The names, settings and victory conditions in each example belong to that game.

## Working with larger games

[Performance and memory](performance.md) · [Runtime limits](api.md#limits) · [Diagnostics and progress checks](decisions.md#trusted-diagnostics)
