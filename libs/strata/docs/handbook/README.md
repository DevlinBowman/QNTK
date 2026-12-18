# Strata Authoring Handbook

[Strata documentation](../README.md) · [Subject index](index.md)

Start with one rule from your game. By the end of the exercise you will have a rulebook that a host can run, a way to inspect what happened and tests for the cases where the rule should refuse an input.

**[Begin with a written rule →](rules.md)** · [Copy the design worksheet](worksheet.md) · [Look up an authoring task](index.md)

## How to use this book

Work through chapters 1 to 3 to author a complete turn. Chapter 3A adds repeated visits, conditional routes and a private decision. Chapters 4 and 5 explain how to add an ability, use an earlier event and handle an interruption. Chapters 6 and 7 cover the player interface and testing.

Keep your own rule beside the examples. For each sentence, identify what you must declare and what Strata will maintain once you declare it.

| Your rule says | What you author | What Strata does when the rule runs |
| --- | --- | --- |
| “Choose a friendly unit.” | A concept for eligible units, a relation to the player and a selection from that set | Evaluates the queries, records the request and checks the answer against the offer |
| “Spend one use if this succeeds.” | The charge and the action or command responsible for it | Commits the charge with the accepted input and rolls it back if that input fails |
| “Follow it to the spot it entered.” | A fact recording the destination and a way to retain its event reference | Keeps that occurrence available for later queries even if the piece changes location |

A declaration describes what should happen. For example, the engine can record a field change, but only your rulebook can say whether the change represents a voluntary step, a push or a swap. The distinction matters to any rule that reacts to one of them.

You can complete the first two chapters on paper. The runnable examples use basic Lua and the [Strata library](../start.md#build-and-run).

## Where a rule lives

Read the [API map](map.md) by task. A rule crosses three layers even when every line of its declaration is Lua.

| Layer | Example question | What the implementation owns |
| --- | --- | --- |
| Native kernel | Which occurrence did this payment belong to? | Entity and event identities, transactions, indexed state and history, execution, suspension and replay. The C API exposes the runtime to trusted hosts. |
| Standard mechanics | How do passes, costs, selections and settlement work together? | Lua builders compile reusable policies to native operations. Helpers also read evidence back for the host. |
| Game rulebook | Which phases require a vote, who can pay, and what does failure mean? | The game names its rules, selects policies and exposes the operations content may call. |

Consider a priority cycle. At setup, `S.Priority.define` builds checks and operations from the roster, window and resolution policy. During a pass the native runtime evaluates those programs. A host then calls session methods to read the decision. Lua also implements the optional player endpoint. A C host has the native instructions and execution contract. Reusing the high-level Lua builders from a C-only authoring tool requires a separate integration.

To follow a declaration from author to player, use [public requirements](../semantics.md), [the inspection loop](loops.md), [timing and settlement](timing.md) and [checking the same rule across five surfaces](testing.md#follow-one-rule-across-five-surfaces).

## Chapter index

| Chapter | What you’ll author | How to check it |
| --- | --- | --- |
| 1 · [Specify a decision](rules.md) | A command signature and its expected outcomes | Walk through a success, a refusal and a boundary case. |
| 2 · [Model state](state.md) | Fields, concepts, relations and constraints | Change one fact and predict which answers should change. |
| 3 · [Build a turn](turn.md) | A command, queries, a fact and a host | Play the turn and compare it with your written cases. |
| 3A · [Compose a recurring turn](loops.md) | A loop with a conditional skip, a private review and repeated visits | Restore a pending answer and trace which grant paid for each skip. |
| 4 · [Compose an ability](composition.md) | An ability that uses a shared action and an earlier event | Run it with and without the required permission. |
| 5 · [Handle time and failure](timing.md) | A policy for requests, payments and interrupted work | Resume after the selected target becomes unavailable. |
| 6 · [Connect a player](players.md) | A surface defining what each player can see and submit | Compare the two players’ views before and after a command. |
| 7 · [Test the design](testing.md) | Tests for refusal, victory and replay | Change a rule and isolate the expectations that should change. |
| [Design worksheet](worksheet.md) | A specification for a rule of your own | Compare it with the [equipment loan example](worksheet.md#borrow-a-tool). |

## Meet Last Stone

> Two players share a pile of five stones. Player 1 starts with the marker. On your turn take one or two stones. If stones remain, pass the marker. If you take the last stone, keep the marker and win.

Last Stone is the handbook’s worked example. Its marker, rules for taking stones and victory condition are all defined in the sample rulebook. Your game supplies its own equivalents. You can play this example on paper while reading. To see the implementation run, start in the Strata directory with [the build prerequisites](../start.md#build-and-run) installed. The sample uses only the engine and its Lua binding.

```sh
cmake -S . -B build -DBUILD_TESTING=ON
cmake --build build
ctest --test-dir build -V -R stones
```

Look for `Player 1: wrong turn` followed by `Player 1 wins.` The host intentionally submits a second command out of turn. Both tests should pass. [Build help](../troubleshooting.md#build-and-loading)

[Game source](../../../../examples/strata/stones/game.lua) · [Scripted match](../../../../examples/strata/stones/play.lua) · [All legal games](../../tests/features/authoring/analysis/stones.lua)

## Choose a shorter route

- **I already have a pile of rules.** Start with [one sentence](rules.md#turn-a-sentence-into-decisions) and fill in the [worksheet](worksheet.md).
- **My mechanics keep getting tangled.** Trace [who owns each decision](composition.md#give-each-decision-an-owner) and [whether two actions really mean the same thing](composition.md#when-to-share-an-action).
- **My game gets stuck.** Trace [what committed before the pause](timing.md#draw-the-commit-boundaries) and [how play can resume](timing.md#distinguish-a-wait-from-a-stall).
- **I need an exact signature.** See the [Lua host reference](../lua.md), [native contract](../api.md) and [standard library](../standard.md).
