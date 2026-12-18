# Memoria storage boundaries

[Public contract](../../README.md) · [Portable tests](../../tests/run.lua) · [Disk recovery](../../tests/features/backends/files.lua)

A caller identifies a record and supplies its value or codec. Memoria owns the storage transaction and reports what it recovered. The caller owns the meaning of the value and the decision to install it.

## Three questions for a change

1. **What must recover together?** A [group](../../README.md#save-related-records) publishes one generation for its sections. A section writer must detect a superseded generation. Keep unrelated records independent when a rollback must affect only one.
2. **What makes the data acceptable?** Memoria checks storage integrity. A codec validates the application's representation. The [Strata adapter](../../memoria/strata.lua) uses the session's own streaming API to validate a proposed replacement. New rules and migration policy belong to the application.
3. **What happens if execution stops here?** Check interruption before publication, reopening with a damaged copy and a competing writer. A successful save must mean the backend accepted publication. Report an incompatible format separately from corruption.

## Work still worth measuring

A grouped update currently republishes the group. Measure encoding, verification, bytes read and bytes written separately before changing its layout. Any optimization must retain atomic publication, stale-writer rejection and a recoverable earlier generation. The original large-collection benchmark uses a game-specific workload and remains with that consumer.
