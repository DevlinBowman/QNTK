# 2. Decide what the game must remember

[Handbook](README.md) · [Subject index](index.md)

Imagine packing the game away halfway through and giving it to a friend. What must you put in the box so they can continue without asking you a question? Then ask what they can work out from those pieces.

## Classify the nouns

| Question | Representation | In Last Stone |
| --- | --- | --- |
| Can I point to a particular one again? | An **entity** with an identity | Player 1, player 2, the shared board |
| Is one unit interchangeable with another? | A number on an entity | The number of stones on the board |
| Which other thing does this belong to? | A reference to an entity | The board's marker points to its holder |
| Can I calculate it from the current state? | A read-only **query** | Finished, or whether the asking player won |
| Is it a choice made before play? | A setting used to build the rulebook | Opening pile size and take limit |
| Must I remember a particular occurrence? | A **fact** in the match history | Who took how many and what was left |

The stones have no individual identity in this game. If one stone carried a curse that followed it into a player's bag, a count would lose information. That rule might justify individual entities, an ordered pile and a membership relation. An illustration of a painted stone alone would not.

## One question, one source of truth

Draw a line from each question to the value that answers it.

```text
board.stones ───────────────► Remaining
      │
      └── equals zero ──────► Finished ──┐
                                         ├── both true ──► Won
board.marker equals asking player ───────┘
```

With separate `player1Turn` and `player2Turn` flags it is possible to give both players a turn or neither. A single marker has one holder. With separate `winner` and `finished` fields you must remember to update both on every path. In this game those answers follow from the marker and the pile. Keep them as queries.

The two players also have fixed `opponent` references. These are part of setup. Each turn can pass the marker without interpreting a player ID as a seat number. If you add a third player, decide how turn order changes before replacing that relationship.

## Author a concept and a relation

When a rule says “choose an enemy,” identify the two questions inside it. What kind of entity can be chosen? Who considers it an enemy? A field like `enemy=true` would give everyone the same answer.

The following block uses the definitions from the [movement example](../../../../examples/strata/rulebook/game.lua). It assumes the game has a `Player` concept, a boolean `present` field and a `control` field that refers to a player. In this two-player game, every permanent controlled by the other player is an enemy.

```lua
local a = require("lua.author")
local R = require("lua.standard.rulebook")

local permanent = R.concept("Permanent", {
    where = function(subject) return a.get(subject, "present") end,
})
local enemy = R.relation("Enemy", {
    from = "Player", to = "Permanent",
    where = function(player, subject)
        return a.negate(a.eq(player, a.get(subject, "control")))
    end,
})
```

Add the two declarations to the rulebook’s `definitions` list if you are building your own version. The supplied game already includes them. The builder turns each declaration into a boolean query. It checks the roles in `from` and `to` before evaluating the relation.

Test the definition on paper before using it in an ability.

| Subject | Enemy of player 1? | Enemy of player 2? |
| --- | --- | --- |
| Present, controlled by player 1 | No | Yes |
| The same piece after player 2 takes control | Yes | No |
| No longer present | No | No |

If your game has allies or neutral pieces, the control comparison may need to account for allegiance. Change the relation and check the table again. Every ability that asks `Enemy` will use the revised definition when you open the new rulebook.

## Write down what must always hold

A condition that must remain true throughout legal play is an **invariant**. Choose the narrowest owner that can enforce it for every way the game can change.

| Invariant | How this game enforces it |
| --- | --- |
| The opening pile and take limit are positive integers | The rulebook builder rejects invalid settings. |
| The marker names a player | Setup starts it on player 1. The only writer follows that player's fixed opponent reference. |
| The pile never becomes negative | The only operation that subtracts checks the available amount first. |
| A finished match has exactly one winner | The last taker retains the marker. Both players' answers use the same victory expression. |

A Strata `ref` establishes a live reference. It cannot tell you that its target is a player. A rule that lets someone choose a new marker holder would need to check the candidate's role. For reusable roles and relationships, see [Combatant and Enemy](../rulebook.md#define-the-rules-once).

## When one field is insufficient

Consider a card game with a hand for each player, a discard pile and cards in play. You need ordered collections, and each physical card must occupy exactly one location. Adding a lone `inHand` flag to each card would leave open whose hand, where in that hand and what happens to the discard pile.

1. Put the participating membership fields in one exclusive group, such as `Location`. That enforces **at most one** claim across those fields and owners.
2. Mark the physical cards that require a claim in that group. That adds **at least one**. A boolean self-claim can represent a location such as being in play.
3. Move the card by releasing the old claim and establishing the new one in one batch. An intermediate write that leaves a required card nowhere can fail on its own.
4. Keep independent relationships separate. A player can own a card while another player holds it. Ownership and location answer different questions.

See the [location tests](../../tests/features/space/grid/location_contract.lua) for rejected duplicates, missing locations and a valid transfer. The [inventory example](../standard.md#try-the-example) shows how to express a transfer with higher-level operations.

## Decide how long identity lasts

A live `ref` suits a player who remains in the match. If a selected character can leave play before an effect resolves, a persistent `id` can preserve which character was chosen. Check existence before recovering a live reference and recheck whether it still qualifies. An `event` identifies a particular occurrence, such as the hit that earned a reward. A player's screen uses its own [published references](../players.md).

**Your turn.** List each stored value, who first sets it, every operation that can change it, and the questions it answers. If two stored values always change together, try deriving one. If a rule can make them disagree legitimately, write that example down.

---

← [Read the rules](rules.md) · [Handbook](README.md) · [Build a turn](turn.md) →
