# Memoria

Memoria saves bytes under a name and retrieves the latest verified copy. Use it for a Strata checkpoint or for data your application already knows how to encode. If a write stops halfway through, the previous save is still available.

[Start here](#save-and-load) · [Related records](#save-related-records) · [Strata](#save-a-strata-session) · [Recovery](#what-happens-when-a-save-fails) · [Backups and migration](#backups-and-migration) · [Streaming](#large-records) · [Backend contract](#storage-backends) · [Tests](#run-the-tests) · [Source guide](memoria/README.md)

## Save and load

Place [memoria.lua](memoria.lua) and the [memoria directory](memoria/) together on the Lua module path. For local files, use LuaJIT and an existing, application-owned directory. Each name identifies an independent record.

```lua
local Memoria = require("memoria")
local saves = Memoria.open { location = saveDirectory, format = "settings-v1" }

local bytes, info = saves:load("settings")
if bytes then
    applySettings(bytes)
elseif info.code == "missing" then
    applyDefaults()
else
    reportProblem(info)
    return
end

local receipt, problem = saves:save("settings", encodeSettings())
if not receipt then reportProblem(problem) end
```

The example's settings functions belong to the application. Memoria accepts binary strings, including empty strings and embedded zeroes. It never evaluates saved data.

Use the same store handle for reading and saving. The first save can create a missing record. For an existing record, load it before updating it. Memoria remembers which generation you read and refuses to overwrite a change made since then. Your code never manages slot numbers, filenames or generation counters.

| Option | Meaning |
| --- | --- |
| `location` | An existing, trusted local directory dedicated to your game's saves |
| `backend` | An alternative to `location`, such as `Memoria.memory()` for tests |
| `format` | An application compatibility tag, defaulting to the empty string. A store can manage several names with the same tag |
| `max_bytes` | Maximum payload per record, 256 MiB by default |

Names start with a lowercase ASCII letter or digit and may also contain underscores and hyphens. Maximum length is 80 characters. The application chooses how to organize names and directories.

## Save related records

Choose a record boundary by asking what would happen if you restored yesterday’s copy of just one value. A wallet and its purchase receipts need to agree. Restoring an unfinished match usually should leave the player’s settings alone.

For a single application value, use `local record = store:record("settings", settingsCodec)`. Call `record:load()`, `record:save(value)`, `record:backup()` and `record:restore(archive)`. The codec provides `encode(value)` returning a string and `decode(bytes)` returning a detached value. Return `nil, reason` to reject input. An optional `MAX_BYTES` bounds the encoded value. Memoria checks that encoded data can be decoded before publishing it. Keep codecs pure.

A group puts several encoded values in one record. The application supplies the names and codecs.

```lua
local player = store:group("player", {
    wallet = walletCodec,
    collection = collectionCodec,
})
local values, info = player:load()
if not values and info.code ~= "missing" then return nil, info end

-- The game decides what a purchase costs and what the player receives.
local changes, reason = planPurchase(values or newPlayer(), selection)
if not changes then return nil, reason end
local saved, issue = player:save(changes)
if not saved then return nil, issue end
```

- Call `group:load()` first. A missing record leaves an empty group ready for its first save. Other failures require investigation.
- `group:save(changes)` publishes all supplied sections together, retaining the previous bytes of omitted sections. `group:replace(values)` requires every declared section. Unknown names fail.
- `group:section(name)` gives a feature only `load()` and `save(value)`. Two separate saves produce two generations. Use a single group save when intermediate states are illegal.
- `group:snapshot()` returns detached values from this handle’s accepted generation. It does not poll the filesystem. Opening, reloading or decoding a group materializes its contents. Each save writes the entire group. Keep large independent checkpoints separate.
- `group:backup()` exports the current verified disk generation. `group:restore(archive)` validates the sections before publication. After a reload, replacement or restore, rebind section handles and rebuild dependent state. An old handle returns `stale`.
- Each record or group handle tracks its own generation. On a conflict, load current data and re-evaluate the operation. Each handle should have one owner.

## Save a Strata session

Strata owns the authoritative state, its history, the checkpoint format and the rules for restoring it. Memoria's [small adapter](memoria/strata.lua) passes Strata's byte stream straight through the same storage path used by every other record.

```lua
local store = Memoria.open { location = saveDirectory, format = catalogVersion }
local match = require("memoria.strata")(store, "match")
local restored, info = match:load(freshSession)
if not restored and info.code ~= "missing" then
    reportProblem(info)
    return
end
local session = restored or freshSession

-- When the application decides to checkpoint
local receipt, problem = match:save(session)
if not receipt then reportProblem(problem) end
```

Use `match:backup()` and `match:restore(archive, freshSession)` for checkpoint archives. Strata must successfully construct a replacement session before Memoria publishes the backup. On success you receive that session and the new storage information.

Open the fresh session with the intended rulebook. Restore returns a separate session. The application decides whether to install it and binds new Porta participants to that session. Player views, live endpoint references, connections and UI objects stay out of the save. Choose a stable compatibility tag based on the game's actual requirements.

From `libs/memoria`, run [the example](../../examples/memoria/checkpoint.lua) twice with the same empty example directory. The first run saves a pending decision. The second opens that decision again.

```sh
directory=$(mktemp -d)
luajit ../../examples/memoria/checkpoint.lua "$directory" ../strata ../strata/build/libstrata.dylib
luajit ../../examples/memoria/checkpoint.lua "$directory" ../strata ../strata/build/libstrata.dylib
```

## What happens when a save fails

[Publication](memoria/storage/publication.lua) holds a lock for one record. It verifies the existing copies, checks the writer's observation, writes a staging file, syncs and closes it, then reads it back and verifies its checksum. A same-directory rename replaces the older copy. The file backend syncs the directory before reporting success. A leftover staging file is never selected during recovery.

After the first acknowledged publication a small initialization marker records that the key has been used. Losing both slots while this marker survives produces `corrupt`. Losing the entire directory, including this marker, is indistinguishable from a fresh install. Maintain independent backups for irreplaceable data.

Each read checks the envelope, identity, length and CRC-32. A damaged copy can be skipped. If one copy is damaged and the other is usable, the returned information has `degraded = true`. A later successful save replaces the damaged copy. Unsupported versions, incompatible formats, I/O failures and configured size limits are reported separately. A newer incompatible save cannot silently roll the game back to an older compatible one.

| Result | Meaning |
| --- | --- |
| `store:load(key)` | Returns payload and information |
| `store:save(key, bytes)` | Returns information about the committed record |
| `store:observe(key)` | Adopts the verified generation for explicit replacement without decoding the payload. Use only when deliberately skipping resume |
| `store:inspect(key)` | Returns verified information without adopting the record for future writes |
| Information | Detached `generation`, `size`, `format`, `checksum` and `degraded` values |
| Failure | Returns `nil, issue`. Use `issue.code` for policy and `tostring(issue)` for a diagnostic |

| Code | Application response |
| --- | --- |
| `missing` | No published copy exists. Starting fresh is an application decision |
| `busy` | Another operation holds this record. Retry later |
| `unread`, `stale` | Read the current copy and reconcile before saving |
| `uncertain` | Publication might have succeeded. Load and inspect the result before repeating an operation |
| `corrupt`, `conflict` | Preserve the evidence and investigate or use a verified backup |
| `format`, `version` | The application tag or storage envelope version is incompatible |
| `limit`, `length`, `invalid`, `key` | Check the size limit, transfer contract, record data or name |
| `codec` | A named application encoder, decoder or section failed. Preserve the existing save and check the diagnostic |
| `callback`, `io`, `verification` | The application callback, backend or verification step failed |

Atomic publication covers **one record**. If a transaction changes multiple values in one Strata session, its checkpoint can carry them together. Coordinating separate sessions, awarding rewards, handling retries across services and choosing save timing belong to the application. An in-memory gameplay change can succeed even when its save fails.

## Backups and migration

`store:backup(key)` returns the complete verified envelope and its information. `store:restore(key, backup)` verifies the name, application tag and integrity before publishing the backup as a new local save. Explicit restore can repopulate a missing or damaged record. An existing valid generation is preserved as the alternate copy. Checksums detect damage. They cannot establish who supplied a backup. Only use trusted application data.

For a custom payload use `store:restore_checked(key, backup, validate)` to check semantics before publication. The validator consumes the full payload through `validate(read, size)` and returns true or `nil, reason`. Raw restore checks only the envelope. A valid envelope with a rejected payload remains an explicit application error on load. Memoria never silently chooses older gameplay data based on a codec error.

When a game changes its own format, open the destination store with the new tag. Supply the old tag and the game's conversion function.

```lua
local nextVersion = Memoria.open { location = saveDirectory, format = "settings-v2" }
local saved, issue = nextVersion:migrate("settings", "settings-v1", convertSettings)
```

The converter receives the old bytes. Return the new bytes or `nil, reason`. The old copy stays in place if conversion fails. Memoria makes no assumptions about the schema or whether two editions of a rulebook are compatible. Backup, restore and this explicit byte converter materialize a whole record.

For streaming conversion during load, pass a table of source formats to `store:load_into(key, consume, migrations)`. Each entry is a function `convert(read, size, write)` that consumes the full old payload and writes the replacement. Return true or its exact byte count. The [tests](tests/features/storage/migrations.lua) exercise partial reads, failed validation, writer exclusion and generation selection.

Memoria verifies the newest intact generation under lock. A current-format record goes straight to `consume(read, size)`. A registered older format enters the same publication path as explicit migration. Before publishing, Memoria verifies the staged envelope and calls `consume(read, size, sourceFormat)` on the new payload. The consumer must accept it and consume all bytes. Hold off on installing its result until the outer load succeeds. Unknown formats fail without trying an older slot. Reopen after an uncertain acknowledgement.

The Strata adapter accepts `checkpoint:load(fresh, migrations, prepare)`. Each mapping supplies an `open()` function returning a compatible source session and `convert(legacy, current)` returning the upgraded session. The adapter streams the source and destination checkpoints. It restores the staged bytes against `fresh` and requires a supplied `prepare(restored)` to succeed before migration commits. QNTK builds these handlers from the game's save declaration.

## Large records

`store:save_from(key, produce)` calls `produce(write)`. Write binary chunks and return the total byte count or true. `store:load_into(key, consume)` verifies the record first, then calls `consume(read, size)`. Read exactly the indicated number of bytes using `read(n)` and return a result. Return `nil, reason` to reject a transfer. Keep callbacks synchronous and use their readers and writers only during the call.

The local backend verifies each copy in 64 KiB blocks. This bounds verification memory while still reading each copy. These operations are synchronous. Choose save points accordingly.

## Storage backends

The [local file backend](memoria/backends/files.lua) uses LuaJIT FFI on macOS and Linux. It relies on local filesystem support for advisory locks, atomic rename and file and directory sync. All writers must participate in the same locking protocol. Keep the directory private to the application and free of unrelated files and symlinks. The [in-memory backend](memoria/backends/memory.lua) runs under Lua 5.5 and LuaJIT and is useful for tests.

A custom backend implements these five operations. Raise errors for failed operations so that absence is unambiguous.

| Method | Contract |
| --- | --- |
| `locked(key, operation)` | Serialize access to this key, return the operation's results, release on success or error |
| `read(name, visit)` | Return nil only for absence. Otherwise call `visit(readAt, size)` on stable bytes and return its result. Reads use zero-based byte offsets and exact lengths |
| `write(name, produce)` | Call `produce(append)` on staging storage and return its result after the write finishes |
| `publish(stage, target)` | Atomically replace the target and return true after publication is durable |
| `discard(stage)` | Remove an abandoned stage if present |

## Run the tests

From this directory, `./tests/run.sh` runs the portable tests under Lua and LuaJIT, then checks actual file locking, interrupted writes, reopening and recovery across processes.

- `./tests/run.sh ../strata ../strata/build/libstrata.dylib` adds the suspended Strata decision test. Use the appropriate shared library path for your platform.
