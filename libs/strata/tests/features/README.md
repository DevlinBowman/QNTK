# Strata feature tests

Start with the behavior under test. A scenario and the `contract_*.lua` checks for the same behavior live together. CTest discovers Lua files recursively here and adds the `adequacy` label to contracts. Keep reusable fixtures in [support](../support/) and comparison helpers in [contracts](../contracts/).

| When investigating | Look in |
| --- | --- |
| A name, argument or expansion that changes meaning during setup | [Authoring](authoring/), especially [catalog identity](authoring/catalog/) and [composition](authoring/composition/) |
| Where a subject can be or how it moves | [State and membership](state/) and [space](space/) |
| Whose turn it is and who can respond | [Match](match/), including [clock transitions](match/clock/) and [priority](match/priority/) |
| Which answers are available and how a player sees them | [Selection](selection/), [targets](targets/) and [player decisions](player/) |
| Who pays and what gets spent | [Payment](payment/), from [costs](payment/costs/) to [settlement](payment/settlement/) |
| What happens to pending work and reactions | [Queue](queue/), [timing](timing/), [intervention](intervention/) and [mandatory settlement](settlement/) |
| Which facts an action produced and what survives later | [Outcomes](outcomes/), [history](history/) and [session recovery](session/) |

From the Strata root, run `ctest --test-dir build -R 'features/payment/' --output-on-failure` for one family. Add `-L adequacy` to select just its contracts. Keep scenario filenames unique across families because the mutation audit identifies witnesses by filename.

[Standard library source guide](../../lua/standard/README.md) · [Worked games](../../../../examples/strata/) · [How the audit checks failures](../../engineering/audit/test-adequacy.md)
