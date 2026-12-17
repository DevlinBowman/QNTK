# A note from the author

[Strata documentation](README.md) · [Authoring Handbook](handbook/README.md)

By the time I’d worked out how to implement any one ability in Quali, I’d usually done a fair amount of work that had very little to do with that particular ability.

Say the whole text of the ability is “Move a friendly unit one space.”

Well, now I have to define what a unit is, what makes it friendly to you, what constitutes a space, what it means to move, how that interacts with occupancy, how something like flight affects that, and so on. And chances are I’ve already had to work most of that out in order to let you move a unit on your turn.

I’d gotten to a point where I could do quite a lot. But if I wanted to add another 5,000 abilities, and none of them were at all derivative of the ones I’d already written, how much of that work could I actually reuse?

**What I wanted to do was distill all of that work down to a set of concepts and rules I could write the rest of the game in.**

That’s why I wanted to give the authoring of the rules themselves as much consideration as the authoring of abilities. I want to be able to sit down and compose a rule set for a game, then write a complementary set of commands and abilities that use the actions I’ve defined in that rule set.

With Strata, I can declare what qualifies as a unit and how to determine whether it’s friendly to a particular player. Those declarations become queries. If control of a unit changes in the middle of a turn, the next time a rule asks that question it gets an answer based on who controls the unit now.

I can define movement as an action and let flight affect the occupancy check. The command I use to move on my turn and the ability I described above can both call that action. If I decide the ability doesn’t use up my movement for the turn, I put that cost on the command. I still only have one definition of movement to maintain.

The other half of this was figuring out what the engine needed to keep track of. Say I write an ability a year from now that reverses the payment for a particular action. There may have been half a dozen other transactions in the meantime.

Strata maintains an event history that the rules themselves can query. An action can return a reference to the exact event it produced. I can use that reference to look up the state of the game at the time or trace what happened as a consequence. The standard library uses a payment’s event reference as a receipt. It records how much came out of each credit so I can reverse that payment once and leave the intervening transactions alone.

I put the work of maintaining state, recording events and enforcing the rules in the native engine. I can describe the game through the public API in Lua. If I’ve declared that an item has to be in exactly one place, I expect the engine to enforce that regardless of which ability tried to put it somewhere else. If a required choice has no options, I expect it to tell me. What to do about it is up to whoever’s designing the game.

I don’t know that I’ve uncovered all the fundamentals yet. Figuring that out is a good part of the reason I’m building Strata. I’d like to be able to spend my time working out what’s interesting about the next ability, knowing that the work I did on the rest of the game still applies.
