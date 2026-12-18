"""Aggregate Lua scenario witnesses and locate missing outcomes in both runtimes."""

from collections import Counter
import csv
import json
from pathlib import Path


def witnesses(directory, size):
    counts = {1: Counter(), 2: Counter()}
    for trace in directory.glob("*.edges"):
        seen = set()
        for row in trace.read_text().splitlines():
            site, mask = map(int, row.split())
            if not 1 <= site <= size or mask not in (1, 2, 3) or site in seen:
                raise ValueError(f"invalid branch trace in {trace}: {row}")
            seen.add(site)
            for bit in counts:
                if mask & bit:
                    counts[bit][site] += 1
    return counts


def lua_outcomes(directory, paths):
    sites = json.loads((directory / "branches.json").read_text())
    if not sites or len(set(map(tuple, sites))) != len(sites):
        raise ValueError("missing or ambiguous Lua branch inventory")
    counts = witnesses(directory, len(sites))
    covered, total = Counter(), Counter()
    missed, unevaluated = [], []
    with (directory / "lua-branches.csv").open("w", newline="") as dest:
        writer = csv.writer(dest)
        writer.writerow(["file", "line", "column", "decision", "false_tests", "true_tests"])
        for i, row in enumerate(sites, 1):
            path, line, column, keyword = row
            if path not in paths:
                raise ValueError(f"unknown Lua branch module {path}")
            writer.writerow(row + [counts[1][i], counts[2][i]])
            if not (counts[1][i] or counts[2][i]):
                unevaluated.append((path, line, column, keyword))
            for bit, label in [(1, "false"), (2, "true")]:
                total[path] += 1
                if counts[bit][i]:
                    covered[path] += 1
                else:
                    missed.append((path, line, column, keyword, label))
    write_locations(directory, "missed-lua", missed)
    with (directory / "missed-lua-decisions.txt").open("w") as dest:
        for path, line, column, keyword in sorted(unevaluated):
            dest.write(f"{path}:{line}:{column} {keyword}\n")
    return covered, total, len(sites) - len(unevaluated)


def native_sites(files, root):
    # Instantiations can repeat a source location. Keep LLVM's own summary
    # authoritative and list locations with no witness in any instantiation.
    for item in files:
        path = Path(item["filename"]).relative_to(root).as_posix()
        seen = Counter()
        for line, col, end, last, yes, no, *_ in item["branches"]:
            key = (line, col, f"to {end}:{last}")
            seen[key, "true"] += yes
            seen[key, "false"] += no
        for key in sorted({key for key, label in seen}):
            yield (path, *key, seen[key, "false"], seen[key, "true"])


def native_misses(directory, files, root):
    missed = []
    with (directory / "native-branches.csv").open("w", newline="") as dest:
        writer = csv.writer(dest)
        writer.writerow(["file", "line", "column", "span", "false_count", "true_count"])
        for row in native_sites(files, root):
            writer.writerow(row)
            for label, count in zip(("false", "true"), row[4:]):
                if not count:
                    missed.append((*row[:4], label))
    write_locations(directory, "missed-native", missed)


def write_locations(directory, kind, missed):
    with (directory / f"{kind}-branches.txt").open("w") as dest:
        for path, line, col, site, label in sorted(missed):
            dest.write(f"{path}:{line}:{col} {site} {label}\n")
