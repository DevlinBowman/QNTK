# Strata editor support

LuaLS reads this directory without loading a game. Open the QNTK or standalone Strata root so it can index both the public modules and these annotations. No editor plugin or game-specific configuration is required.

## Follow a declaration

Start at [the standard library](standard.lua). Each scope has its own directory. A scope's `calls.lua` describes hand-typed public calls, and `generated.lua` fills in the other exports. Use **Go to Type Definition** on a returned value to open its contract.

| Start here | Follow the result |
| --- | --- |
| [Authoring calls](authoring/calls.lua) | [Catalog and linking](authoring/catalog.lua), [definition groups](authoring/definitions.lua), [symbols and fields](authoring/symbols.lua), [families](authoring/families.lua) |
| [Grid and movement calls](space/calls.lua) | [Board construction](space/board.lua), [cells, occupants and queries](space/zone.lua), [patterns and movement](space/patterns.lua) |
| [Participants](turns/participants.lua) | Seat membership, eligibility and turn order |
| [Program builders](operations/calls.lua) | [Definitions and fragments](operations/programs.lua) |
| [Instruction builders](instructions/calls.lua) | [Expressions and operands](instructions/values.lua) |

For example, `Std.Grid` with a cell and member returns a board. Follow `board.zone` to `StrataGridZone`, then `board.zone.cell` to `StrataCellConcept`. Assigning that handle to a game catalog preserves its type. LuaLS can follow explicit assignments. It cannot discover arbitrary keys added during execution by `defineAll`.

## Extend a scope

1. Look up the direct name in [the standard inventory](../docs/standard-calls.md). Read the implementation to verify optional arguments, return order and call forms.
2. In the matching scope folder, add a field to `calls.lua` under `---@class Strata<Scope>Calls`. For overloads, define a typed `function calls.Name(...)` on the class as in [Grid](space/calls.lua). Put result types beside it in a file named for the object they describe. The shared [generator](generate.py) checks the names against the public inventory. [Aliases](aliases.py) refer back to the same signatures.
3. Regenerate and verify from the Strata root.

```sh
python3 -B tools/api_map/standard.py
python3 -B tools/api_map/standard.py --check
python3 -B editor/tests/check.py
```

The last command accepts a path to `lua-language-server` if it is outside PATH. It checks real completion details, hover and type navigation in temporary workspaces. It runs standalone first and also checks the QNTK entry point when present.

LuaJIT reflection supplies parameter order and owner locations. Signatures without a verified contract stay permissive. The engine validates the supplied values. Keep the `table` alternative on the catalog return type so LuaLS permits game-defined fields and infers their assigned types. A string index of `any` would hide those types.
