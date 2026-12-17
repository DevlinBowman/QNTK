"""Compare individual witnessed outcomes across runs without matching unrelated
sites by a line number after their source changes."""

import csv
import json
from pathlib import Path
import sys

from branches import write_locations


def sources(directory):
    data = json.loads((directory / "sources.json").read_text())
    return {key: digest for key, digest in data.items() if key.startswith(("src/", "lua/"))}


def outcomes(directory, unchanged):
    for language in ("lua", "native"):
        with (directory / f"{language}-branches.csv").open(newline="") as src:
            reader = csv.reader(src)
            next(reader)
            for path, line, col, site, no, yes in reader:
                if path not in unchanged:
                    continue
                for label, count in (("false", no), ("true", yes)):
                    if int(count):
                        yield path, int(line), int(col), site, label


def compare(baseline, directory):
    old, new = sources(baseline), sources(directory)
    unchanged = {p for p in old if old[p] == new.get(p)}
    before = set(outcomes(baseline, unchanged))
    after = set(outcomes(directory, unchanged))
    if not before:
        raise ValueError("baseline has no comparable outcomes")
    lost = before - after
    write_locations(directory, "lost", lost)
    write_locations(directory, "gained", after - before)
    skipped = sorted((old.keys() | new.keys()) - unchanged)
    (directory / "uncompared.txt").write_text("".join(p + "\n" for p in skipped))
    print(f"Compared {len(unchanged)} unchanged files, skipped {len(skipped)}. "
          f"Gained {len(after - before)} outcomes, lost {len(lost)}.")
    return not lost


if __name__ == "__main__":
    sys.exit(0 if compare(Path(sys.argv[1]), Path(sys.argv[2])) else 1)
