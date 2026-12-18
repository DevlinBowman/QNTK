# Relay

A two-player duel that uses the same [match façade](../../qntk/qntk.lua) as chess. Run `./bin/qntk examples/relay` from the SDK root or `./bin/qntk test examples/relay` to play through the rules and both layouts headlessly.

## Play

Each player starts with a core, an escort, three energy and one private shield. Destroy the other core to win. **Charge** adds two energy up to six. **Fire** spends one to three energy against a live enemy target. Switch between a complete list of shots and **Group by target**. Both select the same issued command.

Pass control to the defender when the shot appears. **Spend shield** consumes one reserve and prevents one damage without closing the response. **Brace** prevents one more. **Divert** sends a core shot to a surviving escort. **Take the hit** declines the response. Destroying a unit returns one energy to the attacker. The defender takes the next turn.

Both participants use the same local display. The host restricts each participant's projection and previews. Anyone looking at the screen can see the current player's information. Closing during a response preserves the shot, any spent shield and the remaining decision.

## Follow a shot

- [Power](rules/power.lua) declares the starting charge and the executable recharge rate. [The rules](rules/game.lua) use Strata resources to debit energy and shields. The same allowed prices supply proposals and admission.
- [Damage](rules/damage.lua) owns the final recipient, prevention, bounded change and destruction trigger. [Strike](rules/strike.lua) captures that action once and passes the exact destruction occurrence to the reward. [The independent test](tests/damage.lua) runs with Strata alone.
- [The surface](surface.lua) publishes participant data and authorized causes. [Input](ui/input.lua) selects complete routes or groups them with Forma. [The match test](tests/run.lua) checks that both paths produce identical saved bytes.
- [The inspector guide](../../inspector/README.md#inspect-relay) shows how to compare a trial opening with the live match.
