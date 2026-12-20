# Authoring from the game's perspective

**A designer should be able to state a rule, find the things it applies to and explain a play in the language of the game.** Minimize the occasions on which a designer has to think about how Strata represents, executes or stores that rule.

Use this goal alongside the [implementation guide](implementation-guide.md) and [complete game concepts](game-library.md). It describes what a user should be able to rely on. The [query review](../audit/queries/README.md) tracks present capabilities and gaps separately.

## What a designer sees

| Question | Where the answer belongs | What Strata handles |
| --- | --- | --- |
| What makes something an Enemy? | The game's definition, including its relationships and whose perspective matters | Resolving references, checking types and compiling predicates |
| Which enemies are here now? | **World**, the live game. Its things, properties, relationships, active rules and ongoing actions give meaning to the definitions in this match. | Instance identity, membership, indexes, lifetime and evaluation |
| When a permanent attacks, what responds? | **Events**, the occurrences a rule can observe as play unfolds. | Matching the occurrence, binding its participants and delivering the response at the declared stage |
| Which enemies attacked this turn? | **World and History** together. The question names a role, an action and an interval. | Connecting the right participants to the right occurrences and resolving the interval |
| What happened when this unit attacked? | **History**, the game's account of play. An attack, its targets, responses and consequences can each be followed at their own level. | Recording, ordering, attributing and retaining the evidence |
| How did Strata reach that answer? | **Inspection** for a caller with the appropriate access | Exposing the relevant definitions, execution trace and raw records on request |

These are ways of asking about the same game. Keep one authority for each answer. A World query can use History, and a historical occurrence can identify a thing that has since left the World. Neither requires the game to keep a second list of entities or a parallel log.

## What starts a behavior?

**When** awaits an occurrence. “When an opponent attacks” gives the rule a reason to run and supplies the particular attack as context.

**If** checks a prerequisite when execution reaches the clause. “If each opponent attacked this round” consults the round's history at that point. A false result skips the dependent instructions. A later attack cannot wake up a skipped clause.

Both can appear in one rule. In “When this round ends, if each opponent attacked during it”, the closing event initiates the check and identifies the round to inspect.

## What should follow from a definition?

An author who defines Enemy once should be able to use it to test one subject, find all matches, restrict a choice, guard an action and ask about earlier play. Changing the definition should change all those uses together. Each use can supply further constraints without restating the definition.

- **Classification.** If every Enemy must be a Combatant and every Combatant is a Permanent, both properties follow. If Enemy instead means anything an opponent controls, Structure can narrow that broader definition. Preserve what is required, excluded, optional or one of several alternatives.
- **Context.** Use the perspective, population and roles established by the game. If the player issuing an order and the unit carrying it out differ, Attack determines which one attacked. Ask for a game decision when the available context admits several meanings. A choice of index or generated query is Strata's decision.
- **Time.** Distinguish when an event happened from when a classification is evaluated. “Current enemies who attacked this turn” uses current membership. “Who was an enemy when they attacked?” evaluates the relevant relationships at each attack. Moving the question to an earlier time must move all of its dependent reads unless the rule explicitly mixes times. Identify any unavailable evidence.
- **Result.** The same criteria can answer whether anything matched, which distinct instances matched, or which occurrences matched. Preserve the game's ordering and multiplicity. Keep a departed subject identifiable in history and check its current eligibility before acting on it.

## What counts as one happening?

The game defines the unit of interest. One order may produce two attacks by one unit. Each attack may damage several targets. A designer can ask for the order, the two attacks, the single attacker or each application of damage. Following one attack should lead to its own results even when the other attack had identical inputs.

An author decides whether Attack means an attempt, a commitment or a completed action. Once that meaning is established, callers should be able to use Attack directly. Strata handles the operations, records and links needed to recognize that happening. Adding a helper call must leave the number of attacks unchanged. A distinct game event remains addressable even when it shares an implementation with another.

**Level of detail and permission are separate choices.** A rule may need history hidden from a player. Two players may receive different details about the same attack. A designer thinking in player terms still needs to express private rules. The game controls disclosure, including whether a link or even the existence of an event is visible. Trusted inspection can expose the retained raw contents behind a game answer.

## Review a proposed authoring feature

1. Write the question as a player or designer would ask it. Identify which decisions the game has already made.
2. For every additional input, name the game decision it changes. Derive the rest from the owning declarations and context.
3. Change just the rule. Check that selection, execution, history and explanation agree. Then change just the implementation. Check that game answers stay the same.
4. Follow one answer back to its evidence. Check repeated equal actions, a change of control, a departed subject and different viewers. Distinguish an empty result from unavailable evidence.

An author who needs to inspect a raw record should be able to reach it deliberately. An author asking whether an enemy attacked should be done once the game has answered that question.
