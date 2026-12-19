# Rebuild the API map

Edit [the task descriptions](../../docs/handbook/map.md) once. The handbook, printable guide and HTML map share that source. Each task has a title, a description, one or more call names and a relative example link. The generator checks the call names and test paths before writing the map.

Run from the Strata root with Python 3.10 or later and LuaJIT. The printable guide uses ReportLab and Pillow. The full handbook uses the existing Pandoc and Typst pipeline.

```sh
python3 -B tools/api_map/standard.py
python3 -B tools/api_map/standard.py --check
python3 -B tools/api_map/build.py --pdf
python3 -B tools/manual/build.py docs/Strata-Handbook.pdf
```

The [scope definitions](../../lua/standard/authoring/scopes.lua) group public families by purpose. The [direct calls](../../docs/standard-calls.md), LuaLS completions and searchable map all use that grouping. Run `standard.py` after changing the exports, then use `--check` to verify that the files match.

Omit `--pdf` for just the offline HTML. Keep the file in `docs/` for source links. The directory extracts Lua parameter names from the callable exports selected in [exports.lua](exports.lua) and reads C prototypes from [the header](../../include/strata.h). Aliases are counted separately. Lua argument names describe the implementation and cannot establish requiredness, visibility or live legality.

The [ownership check](../../engineering/audit/ownership.md) uses the same inventory. This enumerates nested standard mechanics without requiring an installed game. A factory counts as one callable. Inspect the instance methods it produces through its owner.

The directory covers the modules listed in [catalog.py](catalog.py). A game generates its own commands and queries when it builds a rulebook. Use [public requirements](../../docs/semantics.md) for that vocabulary. Update the module list when adding a new public entry point.
