"""Describe clean execution and list concrete uncovered code for the next contract pass."""

from collections import Counter
import csv
import json
from pathlib import Path
import re
import sys

from branches import lua_outcomes, native_misses

ROOT = Path(__file__).resolve().parents[3]


def metric(name, hits, total):
    if not total or hits > total:
        raise ValueError(f"invalid {name} coverage: {hits}/{total}")
    return f"{name}: {hits}/{total} ({100*hits/total:.2f}%)"


def lua_report(directory, rows):
    sites = (directory / "catalog.txt").read_text().splitlines()
    if len(set(sites)) != len(sites):
        raise ValueError("ambiguous prototype locations in Lua inventory")
    hits = Counter()
    traces = sorted(directory.glob("*.hits"))
    for trace in traces:
        hits.update(set(trace.read_text().splitlines()))
    unknown = set(hits).difference(sites)
    if unknown:
        raise ValueError(f"unexpected Lua prototype: {sorted(unknown)[0]}")
    modules = {s for s in sites if s.split(":")[1] == "0"}
    functions = set(sites) - modules
    by_path = Counter(s.split(":")[0] for s in functions)
    covered = Counter(s.split(":")[0] for s in functions & hits.keys())
    seen, totals, evaluated = lua_outcomes(directory, {s.split(":")[0] for s in modules})
    for module in modules:
        path = module.split(":")[0]
        rows.append([path, covered[path], by_path[path], "", "", seen[path], totals[path]])
    missed = sorted(set(sites) - hits.keys(), key=lambda s: (s.split(":")[0], int(s.split(":")[1])))
    (directory / "missed-lua.txt").write_text("".join(s + "\n" for s in missed))
    return not missed, [f"Lua scenarios: {len(traces)}",
            metric("Lua modules", len(modules & hits.keys()), len(modules)),
            metric("Lua functions", len(functions & hits.keys()), len(functions)),
            metric("Lua decisions evaluated", evaluated, sum(totals.values()) // 2),
            metric("Lua branches", sum(seen.values()), sum(totals.values()))]


def native_report(directory, rows):
    data = json.loads((directory / "native.json").read_text())["data"][0]
    kinds = ("functions", "lines", "branches")
    native_misses(directory, data["files"], ROOT)
    for item in data["files"]:
        path = Path(item["filename"]).relative_to(ROOT)
        counts = item["summary"]
        rows.append([str(path)] + [counts[kind][key] for kind in kinds for key in ("covered","count")])
    lines = []
    for kind in kinds:
        counts = data["totals"][kind]
        lines.append(metric("Native " + kind, counts["covered"], counts["count"]))
    header = (ROOT / "include/strata.h").read_text()
    api = set(re.findall(r"\b(st_\w+)\s*\(", header))
    calls = {fn["name"] for fn in data["functions"] if fn["count"]}
    lines.append(metric("C entry points", len(api & calls), len(api)))
    if api - calls:
        lines.append("Uncalled: " + ", ".join(sorted(api - calls)))
    missed = []
    for fn in data["functions"]:
        if fn["count"]:
            continue
        path = Path(fn["filenames"][0]).relative_to(ROOT)
        missed.append(f"{path}:{fn['regions'][0][0]} {fn['name']}\n")
    (directory / "missed-native.txt").write_text("".join(sorted(missed)))
    functions = data["totals"]["functions"]
    return not (api - calls) and functions["covered"] == functions["count"], lines


def report(directory):
    rows = []
    lua_complete, lua = lua_report(directory, rows)
    native_complete, native = native_report(directory, rows)
    lines = lua + native
    with (directory / "files.csv").open("w", newline="") as dest:
        writer = csv.writer(dest)
        writer.writerow(["file", "functions_hit", "functions", "lines_hit", "lines", "branches_hit", "branches"])
        writer.writerows(sorted(rows))
    result = "\n".join(lines) + "\n"
    (directory / "summary.txt").write_text(result)
    print(result, end="")
    return lua_complete and native_complete


if __name__ == "__main__":
    report(Path(sys.argv[1]))
