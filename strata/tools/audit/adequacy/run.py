"""Measure isolated fault detection with fresh interpreters and a clean control for each witness."""

import argparse
import re
from pathlib import Path
import subprocess
import sys

from faults import FAULTS

ROOT = Path(__file__).resolve().parents[3]
WORKER = Path("tools/audit/adequacy/worker.lua")


def feature_paths():
    """Faults name scenarios by stem, independent of their feature directory."""
    paths = {}
    for path in (ROOT / "tests/features").rglob("*.lua"):
        if path.stem in paths:
            raise ValueError(f"Ambiguous witness: {paths[path.stem]} and {path}")
        paths[path.stem] = path.relative_to(ROOT)
    return paths


FEATURES = feature_paths()


def substitute(source, fault):
    if source.count(fault.original) != 1 or fault.original == fault.replacement:
        raise ValueError(f"expected one distinct substitution in {fault.module}: {fault.original}")
    return source.replace(fault.original, fault.replacement)


def variant(fault):
    module = fault.module if fault.module.startswith("lua.") else "lua.standard." + fault.module
    source = (ROOT / (module.replace(".", "/") + ".lua")).read_text()
    return module, substitute(source, fault)


def execute(options, test, change=None):
    native = isinstance(change, Path)
    library = str(change) if native else options.library
    command = [options.lua, str(WORKER), library, str(test)]
    if change and not native:
        command.append(change[0])
    run = subprocess.run(command, cwd=ROOT, input=change[1] if change and not native else "",
                         text=True, capture_output=True, timeout=options.timeout)
    if run.returncode == 0:
        return "passed", ""
    if change and run.returncode == 12:
        return "unused", ""
    if change and run.returncode == (11 if native else 10):
        return "failed", run.stderr.strip()
    raise RuntimeError(f"{test} exited {run.returncode}: {run.stderr.strip()}")


def matches(test, error, assertion, contract):
    if contract:
        # Trace reduction can prepend a reproducer. Only a failed comparison
        # on the last line counts, never a quoted diagnostic or trace label.
        last = error.splitlines()[-1] if error else ""
        match = re.fullmatch(r"(?:\./)?tests/[^:]+\.lua:\d+: contract\[([^]]+)\] expected .*, got.*", last)
        return bool(match and match[1] == contract)
    if not error.startswith("ASSERT " + str(test) + ":"):
        return False
    line = int(error.split(":")[1])
    return assertion in (ROOT / test).read_text().splitlines()[line - 1]


def assess(options, cases, change, controls, assertion="", contract=""):
    loaded = 0
    for test in cases:
        if test not in controls:
            execute(options, test)
            controls.add(test)
        result, error = execute(options, test, change)
        if result == "unused":
            continue
        loaded += 1
        if result == "failed":
            if matches(test, error, assertion, contract):
                return error
            raise RuntimeError(f"unexpected failure in {test}: {error}")
    if not loaded:
        raise RuntimeError("no witness loaded the changed module")
    return ""


def measure(args, fault, controls):
    change = variant(fault)
    if args.sweep:
        cases = sorted(path for name, path in FEATURES.items() if not name.startswith("contract_"))
        return assess(args, cases, change, controls)
    return check_witness(args, fault, controls, change)


def check_witness(args, fault, controls, change):
    if fault.contract and not args.examples:
        witness = FEATURES["contract_" + fault.contract]
        return assess(args, [witness], change, controls, contract=fault.witness)
    cases = [FEATURES[example] for example in fault.examples]
    return assess(args, cases, change, controls, assertion="" if fault.contract else fault.witness)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("library", type=lambda x: str(Path(x).resolve()))
    parser.add_argument("--lua", default="luajit")
    parser.add_argument("--timeout", type=int, default=180)
    parser.add_argument("--examples", action="store_true", help="use only the original named examples")
    parser.add_argument("--sweep", choices=FAULTS, help="check a fault against all original feature scripts")
    args = parser.parse_args()
    names = [key for key, fault in FAULTS.items() if fault.examples or not args.examples]
    if args.sweep:
        names = [args.sweep]
    controls = set()
    detected = 0
    for name in names:
        hit = measure(args, FAULTS[name], controls)
        detected += bool(hit)
        print(f"{name}: {hit or 'SURVIVED'}", flush=True)
    print(f"{detected}/{len(names)} detected, {len(controls)} clean controls")
    return int(detected != len(names))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
        sys.exit(f"INCONCLUSIVE: {error}")
