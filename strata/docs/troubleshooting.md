# Troubleshooting Strata

[Documentation](README.md) / Troubleshooting · [First command](start.md) · [Diagnostic codes](decisions.md#trusted-diagnostics)

## Build and loading

Start in the directory that contains Strata's `CMakeLists.txt`. Run `ctest --test-dir build -N` to list the tests configured on this machine. With older CTest versions, run `ctest -N` inside `build` and omit `--test-dir build` from the other commands too.

| Symptom | What to check |
| --- | --- |
| CTest lists only C tests | CMake searches for the `luajit` executable during configuration. Check `luajit -v`, then reconfigure with the commands below. |
| CTest lists no tests | Set `BUILD_TESTING=ON`. Check the build directory and remove any test name filter while listing tests. |
| `module 'ffi' not found` | Run the script with LuaJIT. The binding uses its foreign function interface. |
| `module 'lua.strata' not found` | Run LuaJIT from the Strata source directory. Its relative module paths start there. |
| The shared library fails to load or lacks a symbol | Rebuild the library from the same checkout as the binding. Run `ctest --test-dir build -V -R tests/behavior.lua` to see the exact command and library path CMake selected. |

On macOS or Linux, once `command -v luajit` prints the executable path, configure again.

```sh
cmake -S . -B build -DBUILD_TESTING=ON -DLUAJIT="$(command -v luajit)"
cmake --build build
ctest --test-dir build -V -R 'tests/behavior.lua'
```

## My command returned zero or nil

**Zero is a successful result.** A void command, a pause and an integer result of zero can all produce it. Check for pending decisions. For a boolean query, compare the result with `1`. Lua treats zero as true.

**Nil means the input did not commit.** Check the third return value to distinguish an ordinary rule refusal from an input or execution error. In this host pattern, `s` is your session and `revision` is the revision the player saw.

```lua
local result, reason, refusal = s:submit(actor, command, args, revision)
if result == nil then
    local report = s:diagnostic()
    if refusal then print(refusal.operation, reason) end
    if report then print(report.code, report.outcome) end
end
```

If the third value is absent, check the diagnostic and message for an input or execution error. Setup and argument conversion can also raise Lua errors. For failed open or restore, read `Session.last_diagnostic(library)` immediately. Keep diagnostic evidence private. Map only approved feedback to a player.

## I cannot answer a choice

| What you see | Next step |
| --- | --- |
| No request after a probe or preview | Submit the command on the live session. A forecast leaves no pending input. |
| `pending(actor)` returns nil | Check the chooser. A request is visible only to its owner. Also check whether the command already finished. |
| `input.stale` or `input.request` | Refresh the view. Use the current chooser, request ID and revision. Only retry a decision that still applies. |
| `input.not_offered` | Send an offered value or a number within the range. In a [player message](players.md), preserve the exact value and type from the current endpoint. |
| `input.command` while waiting | Answer the request or use a declared interrupt. Ordinary commands resume when no request is pending. |
| `choice.empty` or `choice.insufficient` | Inspect the eligible count and minimum. Check whether the rules guarantee a choice or need a [fallback](concepts.md#choose-a-wait-policy). |

An accepted input may itself carry a report when a rule handles an unavailable choice. Check the result before deciding whether to retry. For a match that appears stuck, inspect [the progress observer](decisions.md#progress-evidence). The host knows which actors, timers and external events can still advance the match.

## A change would put an item in two places

For `membership.conflict`, compare the report's `current` and `proposed` fields and their owners. Find the action that tried to add a second claim. Use the game's transfer operation to release the old claim and establish the new one together. A rejected input leaves the prior state intact. See [membership fields](api.md#membership-fields) for exclusive groups and required membership.

## An activity view cannot read a past event

If `s:latest(name)` returns no match, check whether the fact has occurred in the retained window. If a read reports an expired payload or unavailable history, inspect `s:retention()[name]`. A host that needs individual facts after a round ends must declare that lifetime before opening the session. A running total can survive without the individual records. See [choosing a history policy](performance.md#choose-a-history-policy).

For an earlier field value, pass the retained event to `s:at(event, entity, field)`. The entity must have existed at that event. Strata builds the field index automatically.

## A saved match will not load

Restore the original bytes against a session with the same catalog, including export permissions. Keep the checkpoint binary intact. Inspection writes `STRATA05`. Replay and gameplay write `STRATA06`. With automatic collection lifetime, matching version-five and version-six saves keep their original policy when restored. If you selected a collection policy explicitly, it must match the save. An incompatible version, different catalog, truncated save or failed checksum prevents loading. Keep the original save and matching game build for recovery. See [host calls](api.md#host-calls) and [limits](api.md#limits).

After a successful restore, fetch pending input from the restored session. Bind fresh player endpoints and request new views before submitting anything.
