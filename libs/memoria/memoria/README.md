# Finding a Memoria behavior

[Public API](../README.md) · [Entry point](../memoria.lua) · [Headless runner](../tests/run.lua)

Start at the [store](storage/store.lua) for a public operation. A save enters [locked access](storage/access.lua), selects the current [snapshot](storage/snapshots.lua) and asks [publication](storage/publication.lua) to verify the next generation before replacing a copy.

| What are you changing? | Follow the implementation | Check the behavior |
| --- | --- | --- |
| Key validation, locking or competing writes | [Access](storage/access.lua) validates the key. The [backend](backends/) provides the lock. | [Concurrent writers](../tests/features/storage/concurrency.lua) |
| Binary format and stream limits | [Envelope](format/envelope.lua), [transfers](format/transfer.lua) and [checksums](format/checksum.lua) | [Payloads](../tests/features/format/payloads.lua) |
| Interrupted writes or damaged copies | [Publication](storage/publication.lua) stages writes. [Snapshots](storage/snapshots.lua) select a verified copy. | [Recovery](../tests/features/storage/recovery.lua) and [disk restart](../tests/features/backends/files.lua) |
| Backup, restore or format changes | [Archives](storage/archive.lua) handle backup bytes. The [store](storage/store.lua) coordinates conversions under the record lock. | [Archives](../tests/features/storage/archives.lua), [versions](../tests/features/storage/versions.lua) and [migrations](../tests/features/storage/migrations.lua) |
| Independent records or grouped edits | [Single records](records/single.lua) and [groups](records/group.lua) apply [codecs](records/codec.lua) to application values. | [Record handles](../tests/features/records/handles.lua) |
| Saving a suspended game | The [Strata adapter](strata.lua) streams a checkpoint. The application chooses when to save and resume. | [Strata integration](../tests/integration/strata.lua) |

Run `lua tests/run.lua` for in-memory checks or `tests/run.sh` for both Lua runtimes and disk recovery. The [integration command](../README.md#run-the-tests) also exercises Strata.
