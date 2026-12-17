# Which history still has a job?

> Historical references to external game files and commands use the original sandbox layout.

16 December 2026 · [Original retention comparison](history.md) · [Measurements by round](lifetimes.tsv) · Reproduce the storage experiment (`tools/audit/lifetime/run.py`)

**About one third of growth after setup comes from collections and field writes. An offline encoding preserved every handle and every write while eliminating roughly 87% of the bytes those two sections occupied at the end of each match.** This establishes a feasible storage cost for the same answers. It does not establish a minimum or a reduction in live RAM.

## Measure growth after setup

Both released Iblis mirrors use the same round policy (`quali-on-strata/app/history.lua`) as the original comparison. The first playable checkpoint, immediately after Start, occupied 220,614 bytes in both. The table measures additional storage from there through the last player input. Counting setup gives a misleading impression of collection growth because the initial deal and shuffle alone leave 48,840 bytes of lists.

| After Start | Seed 42, nine rounds | Seed 2, sixteen rounds |
| --- | ---: | ---: |
| Additional checkpoint bytes | 1,121,917 | 2,571,159 |
| Collections | 117,920 | 262,608 |
| Field write rows | 247,492 | 597,299 |
| Combined share of growth | 32.6% | 33.4% |
| Growth with the reversible encoding | 802,887 | 1,822,741 |
| Reduction in total growth | 28.4% | 29.1% |

The remaining two thirds includes invocation structure, facts, rules, inputs, state and other evidence. Procedure and other retained opening and completion records alone account for 389,501 and 875,778 bytes in the final checkpoints. Measure their consumers before assuming that they can disappear.

## Collection values

[World::list](../../src/runtime/collections.cpp) allocates a new handle for every nonempty result. Independent executions can ask for the same ordered sequence thousands of times. For example, the sequence containing player identities 1 and 2 occurred 1,683 times in nine rounds and 3,582 times in sixteen. Two different handles can refer to equal content. Storing the content once preserves the distinction.

| At the final checkpoint, excluding the empty sentinel | Nine rounds | Sixteen rounds |
| --- | ---: | ---: |
| Allocated handles | 4,774 | 10,098 |
| Different ordered values | 329 | 546 |
| Handles in current live fields | 8 | 8 |
| Additional handles in old writes | 103 | 235 |
| Additional handles in other journal evidence | 300 | 688 |
| No remaining typed reference found | 4,363 | 9,167 |
| Previously committed handles read on a later host turn or input, ordinary client | 248 | 628 |

The first four reference categories partition the final handles in order. The read count overlaps those categories. Neither match ended with pending work or an outstanding prompt. During play, 15 and 75 committed positions had pending decisions, and 104 and 264 had queued work. A collector looking only at live fields would miss both, plus archived evidence. In the activity-enabled runs, six and seven handles respectively were read after surviving at least one round transition. All of these were written to skills or memories. A global round reset would be unsafe.

A separate test build cleared payloads without reusing their IDs after settled inputs. It skipped suspended states, marking collection fields including retired entities, queued arguments, accepted input arguments, both sides of writes, typed journal arguments and results, amendments, retargets and request options. A subsequent read of an emptied nonzero slot failed the experiment. Both matches completed with the activity feed, reproduced their own saves on replay and restored successfully. At each sample the serialized sections outside the list store and checksum matched the control. Clearing left the handle slots in place and saved 110,848 and 198,464 bytes respectively. The current public API allows a trusted host to keep a raw handle independently. This experiment cannot identify private host references. It is evidence about these clients only.

## Which state changes matter?

[World::at](../../src/runtime/storage/history.cpp) looks for the first write after a requested position and returns its preceding value. Simultaneous writes share a batch boundary. An older position can also be answered by the current value if nothing changed after that point.

| Evidence | Nine rounds | Sixteen rounds |
| --- | ---: | ---: |
| Write rows | 2,393 | 5,540 |
| Exactly equal before and after | 445 | 1,252 |
| Writes to priority, passed, phase and the two Clock transition fields | 1,429 | 3,155 |
| Distinct committed writes supplying older values to ordinary play | 0 | 0 |
| Same count with both players' activity windows set to 32 | 603 | 1,303 |
| Of those, rows that supplied a different answer from the then-current field at least once | 489 | 1,080 |

These are observed reads of committed prefixes. The instrumented build tracked list access, historical field lookup and changed-field traversal on the active session, excluding independent replay and restoration. It marked the prefix on each accepted input and identified contributing writes by event serial. Reads that stayed inside the input creating the write are outside these counts. The ordinary client did make historical requests. They did not need to retrieve a prior value from a previously committed write. Enabling activity (`games/quali/views/activity/init.lua`) exposed earlier priority, phase, coordinates and other state through the same commands. The activity and ordinary sessions produced byte-identical final saves.

The compiler could see 27 field names across historical reads, change queries and scoped corrections. Including observed activity and ordinary host queries raised the union to 40 names. Some 1,122 and 2,608 writes fell outside even that union. This is a candidate set for further study. A raw journal reader can still inspect the writes, and [takeback verification](../../src/runtime/takeback.cpp) also examines forbidden effects outside its allowed field set. Equal-value writes can matter to that decision. Treat the state lookup index, evidence that a write happened and the full trace as separate responsibilities.

## Reversible storage experiment

| Final bytes | Nine rounds | Sixteen rounds |
| --- | ---: | ---: |
| Original collection store | 166,760 | 311,448 |
| Encoded collections | 18,248 | 31,979 |
| Original writes | 266,493 | 616,300 |
| Encoded writes including all new framing | 37,237 | 88,613 |
| Whole original checkpoint | 1,342,531 | 2,791,773 |
| Whole encoded checkpoint | 964,763 | 1,984,617 |
| Savings without discarding history | 377,768 (28.1%) | 807,156 (28.9%) |

The offline encoding (`tools/audit/lifetime/packing.py`) stores a repeated list as a reference to its first equal sequence, retaining every original slot. Write rows share a field-name dictionary. Variable-length integers encode all numeric values, including both sides of each write, parents, batch references and serials. The decoder reconstructs the original version 5 byte stream. The experiment charges all new framing and journal tags to writes. Other row payloads are copied unchanged. Combining the experimental list sweep with the encoding saved only a further 9,870 and 15,837 bytes. The two savings estimates overlap.

Run from the Strata root with LuaJIT, Python 3, a built library and the sibling fixture available.

```sh
python3 -B tools/audit/lifetime/run.py "$BEFORE_SDK/lib/libstrata.dylib" --legacy
```

The command reproduces the sizes in the TSV and checks exact round trips on all 29 samples. Sample zero is pre-Start, sample one is the opening position, and the final sample is the outcome. The consumer counters and payload clearing used separate temporary native builds. They are not part of the command or shipping library.

The [production comparison](storage.md) measures the implemented formats, field indexes and live memory. Run the same audit without `--legacy` against the current library for actual slot, delta and checkpoint counts.

## Original recommendations

1. Preserve the logical handles and share equal immutable contents. Keep lookup tables local to a branch or aware of rollback and fork ownership. Measure actual heap usage including the index.
2. Encode writes compactly at the checkpoint boundary. Keep every observable write and reconstruct exact positions. Benchmark save and load time before changing the format.
3. Separate historical field indexing from the write trace. Declare host requirements for historical projections alongside rule readers. Verify full inspection, correction barriers and grouped visibility before dropping anything.
4. Consider reclaiming transient list slots only after a host lifetime contract exists. Never reuse an old number for unrelated content. The remaining serialized opportunity is small after sharing, although live allocation costs need their own measurement.
