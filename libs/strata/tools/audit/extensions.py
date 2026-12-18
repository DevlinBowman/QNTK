"""Check the extension ledger's local evidence and report costs separately for each batch."""
from collections import Counter, defaultdict
from pathlib import Path
import re

ledger = Path(__file__).resolve().parents[2] / "engineering/audit/extension-cost.md"
layers = ("content", "rulebook", "standard", "native", "tooling")
counts = defaultdict(Counter)
seen = set()
for line in ledger.read_text().splitlines():
    if not line.startswith("| ") or line.startswith(("| Batch ", "| ---")):
        continue
    batch, case, layer, status, evidence = (x.strip() for x in line.strip("|").split("|"))
    if not batch or not case or (batch, case) in seen:
        raise ValueError(f"Missing or repeated combination in {line}")
    seen.add((batch, case))
    if layer not in layers or status not in ("verified", "open"):
        raise ValueError(f"Unknown classification in {line}")
    path = re.fullmatch(r"\[[^\]]+\]\(([^)]+)\)", evidence)
    if not path or not (ledger.parent / path[1]).is_file():
        raise ValueError(f"Missing evidence in {line}")
    counts[batch].update([layer, status])

if not counts:
    raise ValueError("No extension evidence")
for batch, items in sorted(counts.items()):
    print(batch, *(f"{key}={items[key]}" for key in (*layers, "verified", "open")))
