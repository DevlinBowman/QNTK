"""Join the handbook's task map to callable exports and fail on stale names or examples."""
from collections import defaultdict
from pathlib import Path
import re
import subprocess

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
GUIDE = ROOT / "docs/handbook/map.md"
OUT = ROOT / "docs"
HEADER = "include/strata.h"
ROLES = {
    "lua.standard": "Standard mechanics", "lua.author": "Instruction builders",
    "lua.standard.definition": "Definition builders", "lua.standard.rulebook": "Rulebook",
    "lua.standard.content": "Published vocabulary", "lua.prose": "Structured prose",
    "lua.strata": "Trusted session", "lua.viewer": "Player endpoint", "lua.player": "Player decisions",
    HEADER: "Native C API",
}


def inventory():
    command = ["luajit", str(HERE / "exports.lua")]
    result = subprocess.check_output(command, cwd=ROOT, text=True)
    modules = defaultdict(dict)
    for line in result.splitlines():
        module, name, signature, path, number = line.split("\t")
        assert (ROOT / path).is_file(), path
        assert name not in modules[module], name
        modules[module][name] = (signature, path, int(number))
    source = (ROOT / HEADER).read_text()
    pattern = r"^([\w *]+?\b(st_\w+)\([^;]*?\));"
    for match in re.finditer(pattern, source, re.M):
        prototype, name = match.groups()
        modules[HEADER][name] = (" ".join(prototype.split()), HEADER, source.count("\n", 0, match.start())+1)
    assert set(modules[HEADER]) == set(re.findall(r"\b(st_\w+)\(", source))
    roles = ROLES
    assert set(modules) == set(roles)
    return {m: dict(sorted(modules[m].items())) for m in roles}


def features(modules):
    symbols = {name for calls in modules.values() for name in calls}
    sections = []
    for block in GUIDE.read_text().split("\n## ")[1:]:
        title, summary, body = block.strip().split("\n\n", 2)
        summary = re.sub(r"\[([^]]+)\]\([^)]+\)", r"\1", summary).replace("`", "")
        rows = []
        for line in body.splitlines():
            pattern = r"- \*\*(.+?)\*\* · (.+?) (`.+`) \[Example\]\((.+?)\)"
            label, text, refs, example = re.fullmatch(pattern, line).groups()
            keys = re.findall(r"`([^`]+)`", refs)
            missing = set(keys) - symbols
            if missing:
                raise ValueError(f"Unknown API names in {label}: {missing}")
            path = (GUIDE.parent / example).resolve()
            assert path.is_file(), path
            rows.append((label, text, keys, path.relative_to(ROOT).as_posix()))
        sections.append((title, summary, rows))
    return sections


if __name__ == "__main__":
    modules = inventory()
    print([(m, len(api)) for m, api in modules.items()])
    print([(t, len(rows)) for t, _, rows in features(modules)])
