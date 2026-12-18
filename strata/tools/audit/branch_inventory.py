"""Reconcile the reviewed branch ledger against unfiltered coverage output.
Fail on drift, including new misses, stale witnesses and duplicate dispositions.
"""
import argparse
import csv
from collections import Counter
import hashlib
import json
import os
import subprocess
import tempfile
from pathlib import Path
import sys
from urllib.parse import quote

import dispatch

ROOT = Path(__file__).resolve().parents[2]
LEDGER = ROOT / "engineering/audit/branch-outcomes.csv"
# Pin the reviewed set even when the original machine-local profiles are absent.
BASELINE_SHA256 = "17af56f81ef44103d6aba1b9ba27d581c566dfa018f64f29320d89b12f3eaf5e"
REMOVED = {"removed", "consolidated"}
MISSED = {"invariant", "defensive", "resource", "open"}


def locations(directory):
    for language in ("lua", "native"):
        with (directory / f"{language}-branches.csv").open(newline="") as stream:
            rows = csv.reader(stream)
            next(rows)
            for path, line, column, decision, no, yes in rows:
                for side, count in (("false", no), ("true", yes)):
                    yield f"{path}:{line}:{column} {decision} {side}", int(count)


def check_inventory(label, expected, listed):
    counts = Counter(listed)
    errors = [f"{label}: {key} occurs {n} times" for key, n in counts.items() if n != 1]
    errors.extend(f"{label}: unaccounted {key}" for key in sorted(expected - counts.keys()))
    errors.extend(f"{label}: unexpected {key}" for key in sorted(counts.keys() - expected))
    if errors:
        raise ValueError("\n".join(errors))


def misses(directory):
    return {key for key, count in locations(directory) if count == 0}


def check_witnesses(rows, current):
    sources = json.loads((current / "branches.json").read_text())
    edges = {}
    for index, (path, line, col, keyword) in enumerate(sources, 1):
        for side, bit in (("false", 1), ("true", 2)):
            edges[f"{path}:{line}:{col} {keyword} {side}"] = (index, bit)
    traces = {}
    for row in rows:
        if row["status"] != "witnessed":
            continue
        key, test = row["current"], row["evidence"]
        if not (ROOT / test).is_file():
            raise ValueError(f"missing test {test}")
        if key not in edges:
            continue  # native evidence comes from the aggregate LLVM profile
        if test not in traces:
            path = current / (quote(test, safe="") + ".edges")
            traces[test] = dict(tuple(map(int, line.split())) for line in path.read_text().splitlines())
        site, mask = edges[key]
        if not traces[test].get(site, 0) & mask:
            raise ValueError(f"{test} no longer witnesses {key}")


# Removed decisions have no current coordinates. Keep the frozen baseline
# intact while checking for reintroduction in the relocated implementation.
REMOVED_PATHS = {
    "lua/standard/permission.lua": "lua/standard/rulebook/permission.lua",
    "lua/standard/reactions.lua": "lua/standard/timing/reactions/dispatch.lua",
    "lua/standard/payment/periods.lua": "lua/standard/payment/consent/periods.lua",
    "lua/standard/timing/admission.lua": "lua/standard/timing/execution/admission.lua",
    "lua/standard/measurement.lua": "lua/standard/outcomes/compilation/adapters.lua",
    "lua/standard/outcome_adapters.lua": "lua/standard/outcomes/compilation/adapters.lua",
}


def check_sources(rows):
    for row in rows:
        if row["status"] in REMOVED:
            # The same coordinates may now be occupied by a different expression.
            original = row["original"].split(":", 1)[0]
            path = ROOT / REMOVED_PATHS.get(original, original)
            if row["current"] or row["original_source"] in map(str.strip, path.read_text().splitlines()):
                raise ValueError(f"recheck removed decision {row['id']}")
        else:
            path, line, _ = row["current"].split(":", 2)
            expected = row["changed_source"] or row["original_source"]
            if (ROOT / path).read_text().splitlines()[int(line)-1].strip() != expected:
                raise ValueError(f"decision expression changed at {row['current']}")


def verify(rows, current, baseline):
    dispatch.verify()
    original = [r["original"] for r in rows if r["original"]]
    if baseline:
        check_inventory("baseline", misses(baseline), original)
    digest = hashlib.sha256("\n".join(sorted(original)).encode()).hexdigest()
    if digest != BASELINE_SHA256:
        raise ValueError("changed 414-outcome baseline")
    check_inventory("original", set(original), original)
    sites = dict(locations(current))
    check_inventory("remaining", {k for k, v in sites.items() if not v},
                    [r["current"] for r in rows if r["status"] in MISSED])
    retained = [r["current"] for r in rows if r["current"]]
    check_inventory("current", set(retained), retained)
    for i, row in enumerate(rows, 1):
        status, key = row["status"], row["current"]
        if row["id"] != str(i) or not row["evidence"].strip():
            raise ValueError(f"missing review at entry {i}")
        if status == "witnessed":
            if not sites.get(key):
                raise ValueError(f"missing witness at {key}")
        elif status not in MISSED | REMOVED:
            raise ValueError(f"unknown status {status}")
    check_sources(rows)
    check_witnesses(rows, current)
    return Counter(r["status"] for r in rows)


def verify_native(rows, current):
    """Rebuild each named witness profile in isolation using the instrumented binaries."""
    from run import native_outcomes, tool
    build = current.resolve().parent
    library = build / ("libstrata.dylib" if sys.platform == "darwin" else "libstrata.so")
    groups = {}
    for row in rows:
        if row["status"] == "witnessed" and row["current"].startswith("src/"):
            groups.setdefault(row["evidence"], set()).add(row["current"])
    for test, expected in groups.items():
        if test == "tests/checkpoint/repetition.hpp":
            command = [build / "checkpoint_contract", "--inconsistent"]
        elif test == "tests/allocation.cpp":
            command = [build / "allocation_contract"]
        elif test.startswith("tests/features/") and test.endswith(".lua"):
            command = [tool("luajit"), test, library]
        else:
            raise ValueError(f"unknown native witness runner for {test}")
        with tempfile.TemporaryDirectory(dir=build) as scratch:
            directory = Path(scratch)
            env = dict(os.environ, LLVM_PROFILE_FILE=str(directory / "%p-%m.profraw"))
            subprocess.run(command, cwd=ROOT, env=env, check=True)
            observed = {f"{path}:{line}:{col} {span} {side}"
                        for path, line, col, span, side in native_outcomes(directory, "witness")}
        if expected - observed:
            raise ValueError(f"{test} did not reach {sorted(expected - observed)}")
        print(f"Verified {len(expected)} native outcomes in {test}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("--baseline", type=Path)
    parser.add_argument("--native-witnesses", action="store_true",
                        help="run native witnesses separately with the current coverage build")
    args = parser.parse_args()
    if Path.cwd() != ROOT:
        parser.error("run from the Strata root")
    sys.path.insert(0, str(ROOT / "tools/audit/coverage"))
    from run import fingerprint
    if fingerprint() != json.loads((args.report / "sources.json").read_text()):
        raise ValueError("coverage snapshot differs from the current source tree")
    with LEDGER.open(newline="") as stream:
        rows = list(csv.DictReader(stream))
    counts = verify(rows, args.report, args.baseline)
    if args.native_witnesses:
        verify_native(rows, args.report)
    print(f"Verified {len(rows)} outcomes", dict(counts))
    for language, suffix in (("Lua", "lua/"), ("native", "src/")):
        for field in ("original", "current"):
            selected = [r for r in rows if r[field].startswith(suffix)]
            if field == "current":
                selected = [r for r in selected if r["status"] in MISSED]
            print(language, field, len(selected), dict(Counter(r["status"] for r in selected)))


if __name__ == "__main__":
    main()
