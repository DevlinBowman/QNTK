"""Build temporary Lua chunks with outcome probes. Preserve the original
source line, evaluate each operand once and return its actual Lua value."""

from collections import defaultdict
import json
from pathlib import Path

from .grammar import Grammar

PROBE = "__strata_branch"
DECISIONS = {"and", "or", "if", "elseif", "while", "until", "for"}


class Instrument(Grammar):
    def __init__(self, path, source, sites):
        super().__init__(source)
        self.source = source
        self.path = path
        self.sites = sites
        self.inserts = defaultdict(list)
        # Check the parser against the lexer even when a skipped expression
        # would still compile and all scenarios would still pass.
        self.unprobed = {i for i, t in enumerate(self.tokens) if t.group() in DECISIONS}

    def register(self, index):
        if index not in self.unprobed:
            raise ValueError("duplicate or unexpected branch probe")
        self.unprobed.remove(index)
        token = self.tokens[index]
        position = token.start()
        line = self.source.count("\n", 0, position) + 1
        column = position - self.source.rfind("\n", 0, position)
        self.sites.append([self.path, line, column, token.group()])
        return len(self.sites)

    def wrap(self, start, stop, index):
        site = self.register(index)
        self.inserts[self.tokens[start].start()].insert(0, f" {PROBE}({site},(")
        self.inserts[self.tokens[stop-1].end()].append("))")

    def early_exit(self, loop):
        self.inserts[self.tokens[self.index-1].start()].append(f"{loop}=false; ")

    def iteration(self, index):
        # An early break reaches the statement after the loop without a
        # final iterator test. Return and error skip that statement entirely.
        site = self.register(index)
        flag = f"{PROBE}_done_{site}"
        self.inserts[self.tokens[index].start()].append(f"do local {flag}=true; ")
        self.take()
        while self.accept(","):
            self.take()
        if not self.accept("="):
            self.take("in")
        self.values()
        self.take("do")
        self.inserts[self.tokens[self.index-1].end()].append(f" {PROBE}({site},true); ")
        self.block(flag)
        self.take("end")
        self.inserts[self.tokens[self.index-1].end()].append(
            f" if {flag} then {PROBE}({site},false) end end ")

    def render(self):
        if PROBE in self.source:
            raise ValueError("reserved coverage name")
        if any(t.group() == "goto" for t in self.tokens):
            raise ValueError("goto is not supported by the coverage tracer")
        try:
            self.block(None)
            if self.peek():
                raise ValueError("unexpected block terminator")
        except (ValueError, IndexError) as exc:
            offset = self.tokens[self.index].start() if self.peek() else len(self.source)
            line = self.source.count("\n", 0, offset) + 1
            raise ValueError(f"{self.path}:{line}: {exc}") from exc
        if self.unprobed:
            token = self.tokens[min(self.unprobed)]
            line = self.source.count("\n", 0, token.start()) + 1
            raise ValueError(f"{self.path}:{line}: missing {token.group()} probe")
        parts, start = [], 0
        for offset in sorted(self.inserts):
            parts.append(self.source[start:offset])
            parts.extend(self.inserts[offset])
            start = offset
        parts.append(self.source[start:])
        return "".join(parts)


def prepare(directory):
    sites = []
    for path in sorted(Path("lua").rglob("*.lua")):
        source = Instrument(path.as_posix(), path.read_text(), sites).render()
        target = directory / "instrumented" / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(source)
    (directory / "branches.json").write_text(json.dumps(sites))
