# 1. Read the rules like a designer

[Handbook](README.md) · [Subject index](index.md)

Start with a moment where a player makes a decision. Write down what the table looks like before the decision, what the player says and what everyone at the table can agree happened afterward. This gives you a way to judge the software before writing any.

## Turn a sentence into decisions

> On your turn take one or two stones. If stones remain, pass the marker. If you take the last stone, keep the marker and win.

Imagine only one stone remains. The player says “two.” Would you take the last stone for them? Let them take a stone from the box? Ask again? “One or two” leaves that case open. For Last Stone we will reject the request, explain why and let the same player try again.

| Words on the page | Decision the program needs | Last Stone's answer |
| --- | --- | --- |
| “On your turn” | Who is entitled to act? | The player with the marker, while play continues |
| “Take” | Who chooses the amount? | The acting player supplies a whole number |
| “One or two” | What are the bounds? | At least one, at most the take limit and at most the pile size |
| “If stones remain” | When is the condition evaluated? | After subtraction |
| “Pass the marker” | To whom? | The other player in this two-player game |
| “Win” | What becomes impossible? | Any further take, including one by the winner |

Separate what the rule says from choices you made to close a gap. Here we also decided that a take is indivisible. Nobody can respond between removing stones and passing the marker. A response window would change our design.

## Play one turn badly

A useful written example includes an attempt that should fail. Put the marker in front of player 1 and five stones between the players.

| Proposal | Expected result | Stones | Marker | Winner |
| --- | --- | ---: | --- | --- |
| Start | Ready | 5 | 1 | None |
| Player 1 takes 2 | Accept | 3 | 2 | None |
| Player 1 takes 1 | Wrong turn | 3 | 2 | None |
| Player 2 takes 2 | Accept | 1 | 1 | None |
| Player 1 takes 2 | Too few stones | 1 | 1 | None |
| Player 1 takes 1 | Accept | 0 | 1 | 1 |
| Player 1 takes 1 again | Game over | 0 | 1 | 1 |

The last row reveals a subtle bug in a first design. The winner holds the marker. A check for the marker alone would still give the winner authority. Write “play is still open” as a separate condition. The two refusals near the end also tell us which explanation should take precedence.

## Give a proposal a precise meaning

Call this proposal `Take(amount)`. The host knows which player is speaking. The player supplies only the amount. The session determines whose turn it is, how much remains and whether anyone has won.

We will call an accepted occurrence `Taken(player, amount, left)`. The past tense matters. A bot asking whether two is legal should never announce a take. Recording the remaining count makes it possible to explain that particular turn even after the pile changes again.

These names become a small vocabulary for the whole game. “Can I take two?” is a check. “Take two” is a request. “Player 1 took two” is evidence.

## Try it with your own rule

Pick the smallest interesting decision. “Resolve combat” may be too broad. “Pay one energy to block one hit” is easier to trace. Could the hit disappear? Does a block consume energy if it prevents zero damage? Who is allowed to block for a teammate? Each answer could change the order of operations.

Write one successful example, one refusal and one boundary case. Mark any unresolved question as a design choice. A person reading your three examples should be able to tell when the implementation is wrong.

## Draft a command signature

Write the name of the command and its arguments before writing its body. In Last Stone the signature is `Take(amount:int)`. The player chooses an amount. The host identifies the actor. The rulebook reads the pile and marker from the session. Allowing the player to supply the pile size or the marker holder would give them control of facts the game already knows.

For your command, cross out any argument that can be read from the match. Then list what another rule will need to know afterward. That list is the starting point for your fact declaration. In the next chapter, decide which values must persist after the command finishes.

---

[Handbook](README.md) · [Model state](state.md) →
