# What Strata keeps during a match

> Historical references to external game files and commands use the original sandbox layout.

16 December 2026 · [Raw trials](storage-trials.tsv) · [Round samples](storage-rounds.tsv) · [Earlier measurements](lifetimes.md) · [Authoring guide](../../docs/performance.md#track-field-history-and-temporary-collections)

Both builds used the same Iblis mirror, strategy, current Lua modules, activity sources and four round limits. The baseline already applied the [first retention changes](history.md). The measured fixture explicitly selected the host's historical fields and published collections. The current fixture (`quali-on-strata/app/history.lua`) leaves both decisions to Strata. Index counts can now depend on which projections have run. No game names or round boundaries enter the engine.

| Match | Decisions after Start | Winner | Final HP | Retained entries, both builds |
| --- | ---: | --- | --- | ---: |
| Seed 42, nine rounds | 241 | Player 1 | 16 / 0 | 8,260 |
| Seed 2, sixteen rounds | 583 | Player 1 | 4 / 0 | 18,453 |

The paired check (`tests/integration/history_match.lua`) gave both players 32 entries of activity and compared every response and selection. The two libraries agreed on every row, including arguments, results, parent and reference positions and opaque event handles. Each build reproduced its own checkpoint on restore and replay. With the original collection policy the new library also migrated the old checkpoint, reproduced it in the new format on replay and agreed on every entry. A separate inspection comparison checked effects against the full trace. All 29 baseline samples matched the [original measurements](lifetimes.tsv).

## Memory and checkpoint size

Values are medians in bytes. Growth is the median of each process's own end minus start. Subtracting two independently computed medians can give a different result.

| Measurement | Nine before | Nine after | Sixteen before | Sixteen after |
| --- | ---: | ---: | ---: | ---: |
| Live native allocation growth | 1,904,800 | 1,251,824 | 4,134,368 | 2,702,496 |
| Live native allocations at outcome | 25,001,840 | 24,353,936 | 27,243,840 | 25,777,232 |
| Lua heap at outcome | 22,144,776 | 22,129,260 | 22,193,056 | 22,204,384 |
| Process resident bytes before Start | 96,681,984 | 100,286,464 | 99,303,424 | 94,666,752 |
| Process resident bytes at outcome | 113,868,800 | 115,228,672 | 118,538,240 | 114,655,232 |
| Native bytes released by session close after verification | 24,334,128 | 23,682,992 | 26,556,560 | 25,136,016 |
| Checkpoint | 1,342,531 | 309,674 | 2,791,773 | 546,837 |

Native allocation growth dropped 34.3% and 34.6%. The catalog and opening state account for most of the session's native footprint. Closing the session released 2.7% and 5.3% fewer bytes. Resident memory includes code, allocator reserves, LuaJIT and the host. End-of-match RSS ranges overlap in both comparisons. Median RSS rose 1.2% in the shorter match and fell 3.3% in the longer match. The corresponding starting medians moved in the same directions. These measurements do not establish a reduction in process RSS.

The sandbox benchmark’s macOS probe (`sandbox/strata/tests/support/history/memory.lua`) collects Lua garbage twice and samples malloc zones, the Lua heap and current task resident size after opening and at the outcome, before saving or verifying. These are different views of process memory and should not be added together. The separate close measurement releases replay, restore and fork sessions first. It includes the match catalog. Memory probes run outside the timers. On other platforms the native and resident columns are unavailable and report zero.

## CPU time

Seven fresh LuaJIT processes per build and seed, alternating build order. Median process CPU milliseconds from the benchmark (`tests/integration/history_benchmark.lua`). Both libraries used CMake Release settings. Module loading, fixture assembly and one inspection warmup precede admission. Play includes Start, both viewers, menus, strategy and commands through the final view. Each fork sample averages ten fork and release operations.

| Operation | Nine before | Nine after | Sixteen before | Sixteen after |
| --- | ---: | ---: | ---: | ---: |
| Admit | 66.22 | 72.05 | 65.06 | 64.28 |
| Play | 295.96 | 303.07 | 1,255.92 | 1,308.17 |
| Save | 2.89 | 1.65 | 5.93 | 3.18 |
| Restore | 6.89 | 6.24 | 10.97 | 9.44 |
| Replay | 20.23 | 21.15 | 44.67 | 43.15 |
| Fork and release | 0.862 | 0.814 | 1.079 | 0.977 |

Saving took 43.0% and 46.3% less CPU time. Median play took 2.4% and 4.2% longer. Play ranges were 274–501 versus 279–492 ms and 1,163–1,555 versus 1,186–1,450 ms. The ranges overlap substantially. In an [earlier seven-run comparison](storage-earlier-trials.tsv) before a decoder cleanup, the changes were +2.6% and −0.1%. These runs show a clear saving benefit and leave the size of any gameplay cost uncertain.

## What changed inside the engine

| Evidence at outcome | Nine rounds | Sixteen rounds |
| --- | ---: | ---: |
| Logical collection handles | 4,774 | 10,098 |
| Unpublished slots retired | 4,363 | 9,167 |
| Remaining nonempty handles | 411 | 931 |
| Distinct retained contents | 101 | 228 |
| Write records preserved | 2,393 | 5,540 |
| Reconstruction index entries | 891 | 2,057 |
| Changed-entity index entries | 34 | 83 |
| Invocation and completion records | 3,098 | 6,960 |
| Rule records | 846 | 1,785 |

1. The [collection store](../../src/runtime/collections/store.cpp) compares ordered contents on hash collisions. Separate handles may refer to one payload. Forks share immutable pages and detach their lookup table on insertion.
2. The [checkpoint codec](../../src/session/storage/journal.hpp) writes bounded integers and first-use labels for all rows. Version six also separates value definitions, slot references and suspended scratch. Inspection retains the version-five layout.
3. [Catalog analysis](../../src/catalog/history/plan.cpp) finds historical field reads in reachable operations and reactions. For fields read only by the host, the current engine builds an index on the first historical read and updates it on later writes.
4. The [index](../../src/runtime/storage/history.cpp) skips identical stored values and preserves simultaneous batch visibility. A redundant write still counts when [checking an undo](../../tests/features/history/corrections/contract_takeback.lua).
5. [Collection retirement](../../src/runtime/collections/lifetime.cpp) checks typed references in the command suffix and protects all scratch across nested suspensions. It avoids scanning the entire match after every input. The published policy releases temporary contents. It keeps one slot per committed allocation and preserves a published handle even after its originating fact expires.
6. Opening, completion and rule rows occupied 491,361 and 1,090,387 bytes in version five. Their identities supply suspended frame anchors, ancestry, work origins and correction evidence. The [journal](../../src/runtime/storage/history/journal.hpp) shares repeated labels in memory and the codec stores each spelling once. Removing these rows would change observable history.

The resulting store still grows with published data, logical slots, retained operations and replay inputs. Neither measured match establishes a universal memory bound.

## What happens without storage hints?

The [follow-up trials](automatic-history.tsv) compare the previous version-six build with the automatic policy. Both use the same updated Lua layer and the same round limits, with no list of host fields or collection policy. The previous build kept every temporary collection by default. Each cell shows the median of five fresh processes per build and seed, alternating build order. The timed run plays without an activity panel. A separate paired run with 32 entries of activity compared every player response, selection and retained row. Both runs checked replay and restore.

| Metric | Nine rounds, previous → automatic | Sixteen rounds, previous → automatic |
| --- | ---: | ---: |
| Checkpoint bytes | 317,571 → 309,674 | 558,197 → 546,837 |
| Live native bytes at outcome | 24,372,064 → 24,318,992 | 25,837,200 → 25,742,768 |
| Native growth from opening, bytes | 1,273,232 → 1,240,368 | 2,701,296 → 2,676,576 |
| Resident process bytes at outcome | 117,571,584 → 113,754,112 | 118,865,920 → 115,982,336 |
| Gameplay CPU time, ms | 291.3 → 306.6 | 1,196.5 → 1,236.2 |

Automatic cleanup reproduced the checkpoint sizes and retired collection counts of the earlier manually configured runs. Without the panel, the automatic build indexed 90 and 268 field changes for reconstruction, down from 891 and 2,057 with the explicit field list. A host that reads past values can add indexes during play. The small decreases in native growth came with higher median gameplay CPU time in these trials. Timing and resident memory ranges overlap. The comparison measures the combined effect of the native changes and does not isolate individual costs.

## Reproduce

For the follow-up, use the previous version-six SDK and the automatic SDK and pass `5` after the SDK paths to `compare.py`. The original comparison used a version-five baseline and explicit field and collection options in the newer build. Run from Strata with the sibling game available. The comparison uses the new SDK's Lua layer for both native libraries so an authoring change cannot skew one side. The match check takes the older library as its optional third argument.

```sh
python3 -B tools/audit/lifetime/compare.py "$BEFORE_SDK" "$AFTER_SDK"
for seed in 42 2; do
    luajit tests/integration/history_match.lua "$AFTER_SDK/lib/libstrata.dylib" "$seed" "$BEFORE_SDK/lib/libstrata.dylib"
done
python3 -B tools/audit/lifetime/run.py "$AFTER_SDK/lib/libstrata.dylib"
python3 -B tools/audit/lifetime/run.py "$BEFORE_SDK/lib/libstrata.dylib" --legacy
```
