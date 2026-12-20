# From a Strata capability to a game

[Current direction](README.md) · [Standard capabilities](../docs/standard-capabilities.md) · [Authoring manual](declarative-authoring.md)

**Start with the decision you own.** A game author decides what a deck means and when a card can leave it. Strata supplies membership checks and the mechanics of moving a member. Each play supplies the actual player, card and outcome.

## Two paths meet in a play

```text
DATA       Std.Thing → card → emberFox → one live copy
                                              │
                                         participates in
                                              │
BEHAVIOR   Transfer → TakeCard → a use in Take → one execution
                                                   ├─ deck.left
                                                   └─ hand.entered
```

The data path describes SX today. The behavior path is a worked example using SX’s Zone declarations with a test player. SX itself has no seated players or Take command yet.

| I want to… | What I supply | What I can follow |
| --- | --- | --- |
| Define a kind of thing | A symbol and a definition | `card` → its property types and constraints |
| Register content | Rows checked against that definition | `emberFox` → the template belonging to `card` |
| Put a copy into play | An opening request or a creation rule | Entity → source model → declaration |
| Define a location | A Zone with an owner type and accepted type | `deck` → `player` and `card` |
| Define a game action | A name, standard operations and game conditions | `TakeCard` → source, destination, requirements |
| Use it in a rule | A call site and the sources of its arguments | Application → the definition it invokes |
| Explain a play | A particular execution or occurrence | What ran, who participated and what changed |

See [Concept](vocabulary/concept.md) for the definitions of Rules, Things, Actions and Occurrences. A [Packet](vocabulary/packet.md) identifies one undertaking of an authored behavior. A single use can run many times or be skipped.

## 1. Specify the data once

SX declares seven concepts. The names on the left belong to the game. The standard families on the right supply their behavior.

```text
game      Std.Thing          Shared owner of the arena
player    Std.Participants   Roster, eligibility and succession
card      Std.Thing          name, type, optional hp, optional ability
deck      Std.Zone           player → card
hand      Std.Zone           player → card
grave     Std.Zone           player → card
arena     Std.Zone           game  → card, visible to everyone
```

The same declaration can support different setup decisions. Choose one of these paths for a given set of rows.

| Setup intent | Existing API |
| --- | --- |
| Validate one row | `entities.card:check(row)` |
| Register templates only | `entities.card:load(rows)` |
| Request a copy of a registered model | `entities.card:create("emberFox")` |
| Register and request one of each | `entities.card:createAll(rows)` |
| Request one empty game entity | `entities.game:create()` |

These Lua calls describe setup. The [creation catalog](../libs/strata/lua/standard/creation/catalog.lua) assigns physical IDs when a match opens. Creating a subject during play uses [DefineCreation](../libs/strata/lua/standard/creation.lua). The table syntax alone grants no gameplay authority.

In the current SX opening, entity 1 is the game. Entities 2, 3 and 4 are Ember Fox, First Light and Stone Warden. Ember Fox starts with 3 HP. A change to one copy leaves the model and its other copies intact. First Light has no HP value. The generated presence flag preserves the distinction between absent HP and zero HP.

## 2. Separate the capability from its use

```lua
local Strata = require("strata")
local Std = Strata.Std
local C = ...

return {
    deck = Strata.Concept(Std.Zone) {
        owner = C.player,
        accepts = C.card,
    },
}
```

Here `C` contains the declarations supplied by the preceding content file. One Zone declaration describes an ordered collection **per owner**. A player’s deck is that player’s list. A card is an entity that can be in that list. The game does not allocate a separate deck entity for each player.

| Reference | Declaration | Execution | Result or observation |
| --- | --- | --- | --- |
| `deck.add` | Generated Action | Procedure | No return value. A successful addition publishes `deck.entered`. |
| `deck.remove` | Generated Action | Procedure | No return value. A successful removal publishes `deck.left`. |
| `deck.contains` | Generated Query | Query | Boolean for this owner and member |
| `deck.members` | Generated Query | Query | Ordered list of card references for one owner |
| `deck.owners` | Generated Query | Query | List of player references containing this card |
| `deck.assigned` | Generated Query | Query | Boolean for membership anywhere in the exclusivity group |
| `deck.entered`, `deck.left` | Generated fact definitions | Published when the change occurs | Each publication identifies the owner and member |

The reference `C.deck.add` points to `Action.deck.add`. The procedure implements it. A fact describes what can be observed. An occurrence is one actual publication with particular participants. A later repetition has a different identity.

**Check the scope of exclusivity.** SX’s zones default to separate groups. If a card can occupy only one of several zones, give those zones a shared exclusivity group. Transferring a card on one path alone cannot establish that global rule.

## 3. Give a game decision a name

Suppose a game lets a player take a specified card from their deck into their hand. The following excerpt assumes bound Zone handles and an existing rulebook assembly.

```lua
local TakeCard = Std.Symbol("Action", "TakeCard")
local transfer = Std.Transfer(TakeCard, zones.deck, zones.hand)

local actor = Std.Author.actor()
local take = Std.Command("Take", "card:ref", {
    Std.Author.invoke(TakeCard, actor, actor, Std.Author.arg("card")),
})
```

Include `take` in the command definitions and compose `transfer` with the Zone library. The two occurrences of `actor` bind the source owner and destination owner. The game chooses whose collections participate. A rule for drawing the top card would also need to specify which card to take.

| Scope | Meaning in this example |
| --- | --- |
| Standard | `Std.Collections.Transfer` supplies the membership change and paired publication. |
| Game | `TakeCard` fixes the two endpoints. `Take` exposes a command that supplies both owners. |
| Execution | One accepted command invokes the action for the requested card. |
| State | The source loses the member and the destination gains it in one batch. |
| Evidence | `deck.left` and `hand.entered` identify the two consequences of that transfer. |

A headless test with one player and one card produced one of each fact, zero calls to `deck.remove` or `hand.add`, and the same result after restore and replay. A second attempt failed because the card had already left.

**Choose the boundary you mean.** To observe every arrival, follow `hand.entered`. To observe only this game action, follow `TakeCard`. A restriction on `hand.add` alone does not govern `Transfer`. Transfer checks destination membership constraints directly. A custom restriction intended for every arrival must cover each admission path until the standard supplies a shared rule for it.

## 4. Apply the same questions elsewhere

| Standard capability | The game decides | Evidence to follow |
| --- | --- | --- |
| Space · Grid and Move | The board, allowed displacements and occupancy policy | Which unit departed, its prior coordinates and its destination |
| Costs · Payment | What can pay, who chooses and which terms must succeed together | The commitment, actual debits and selected subjects |
| Intervention · Prevention | Which incoming changes qualify and how much may be prevented | Which grant applied and how much remained |
| Consequences · Settlement | Which conditions require treatment and when the match ends | The affected subjects, treatments and settlement waves |

## 5. Navigate by the question

These six questions guide the Inspector design. In the terminal, press **s** for the standard library or **d** for game declarations. From **Collections → Define membership → DefineZone**, open a linked Zone. **Native** returns to the constructor. **Capabilities** follows its actual outputs, **Storage** opens its field and **Membership** lists owners with members. An empty list means there are no populated collections in the current state.

For a Thing, **Models** opens registered rows when present. **Instances** follows live objects linked to the declaration at setup. An object’s **Source** opens its original data. These links use the current game and session. The map below includes further navigation goals.

| View | Start with | Follow to |
| --- | --- | --- |
| Standard | What can I use? | [The 13 scopes](../docs/standard-capabilities.md), inputs, guarantees and originating implementation |
| Game | What did I specify? | User declarations, relationships, registered models and authored actions |
| World | What exists now? | Live identities, current values, ownership and membership |
| Execution | What happened? | Decisions, applications, packets, work and individual occurrences |
| Compilation | How is this implemented? | Generated symbols, storage, programs and their dependencies |
| Diagnostics | Why did it fail or disappear? | Refused check, input, retention policy or unavailable evidence |

**Remaining gap.** The [public surface](../libs/strata/lua/standard.lua) indexes calls. The [catalog](../libs/strata/lua/standard/authoring/named.lua) preserves family information for named declarations. Neither alone describes every capability’s inputs, constraints, generated operations and observable facts. Strata should expose these relationships from the definitions that already produce them. A browser should follow recorded references and leave missing links visible.

A useful acceptance check is to start with `hand.entered`, find the exact transfer that published it, follow the application to `TakeCard`, then find both Zone declarations and the standard implementation. Following a different arrival at the same hand must lead back to its own cause.
