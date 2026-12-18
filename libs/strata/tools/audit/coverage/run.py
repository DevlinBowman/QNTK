"""Run clean CTest scenarios with separate native and LuaJIT coverage instrumentation."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import sys

from report import report
from branches import native_sites, write_locations
from compare import compare
from lua_branches import check, instrument
from retention import coverage_run

ROOT = Path(__file__).resolve().parents[3]
TRACE = Path("tools/audit/coverage/trace.lua")
OUTPUT = ROOT / "build/coverage"


def tool(name):
    path = shutil.which(name)
    if path:
        return path
    if sys.platform == "darwin":
        return subprocess.check_output(["xcrun", "--find", name], text=True).strip()
    raise RuntimeError(f"missing {name}")


def invoke(*cmd, **options):
    subprocess.run(cmd, cwd=ROOT, check=True, **options)


def fingerprint():
    paths = [Path("CMakeLists.txt")]
    for folder, suffixes in (("lua", [".lua"]), ("src", [".cpp", ".hpp"]),
                             ("include", [".h"]), ("tests", [".lua", ".c", ".cpp", ".hpp"]),
                             ("tools/audit/coverage", [".lua", ".py"])):
        paths.extend(p for p in Path(folder).rglob("*") if p.suffix in suffixes)
    return {str(p): hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(paths)}


def configure(directory, jobs):
    build = directory.parent
    launcher = directory / "trace.sh"
    command = [tool("luajit"), str(TRACE), str(directory)]
    launcher.write_text('#!/bin/sh\n# Run one instrumented feature.\nexec ' +
                        ' '.join(map(shlex.quote, command)) + ' "$@"\n')
    launcher.chmod(0o700)
    flags = "-O0 -g -fprofile-instr-generate -fcoverage-mapping"
    env = dict(os.environ, LLVM_PROFILE_FILE=os.devnull)
    invoke("cmake", "-S", ".", "-B", build, "-DBUILD_TESTING=ON", "-DLUAJIT=" + str(launcher),
           "-DCMAKE_C_COMPILER=" + tool("clang"), "-DCMAKE_CXX_COMPILER=" + tool("clang++"),
           "-DCMAKE_CXX_FLAGS=" + flags, "-DCMAKE_SHARED_LINKER_FLAGS=-fprofile-instr-generate", env=env)
    # An interrupted measurement can leave objects compiled against older
    # headers with the same timestamp. Never merge them into a fresh profile.
    invoke("cmake", "--build", build, "--clean-first", "-j", str(jobs), env=env)


def collect(directory, jobs):
    command = ["ctest", "--test-dir", directory.parent]
    tests = json.loads(subprocess.check_output(command + ["-E", "^contract_mutations$", "--show-only=json-v1"]))["tests"]
    scripts = [t["name"] for t in tests if t["command"][0] == str(directory / "trace.sh")]
    if not scripts:
        raise RuntimeError("missing instrumented Lua tests")
    (directory / "scenarios.json").write_text(json.dumps([t["name"] for t in tests], indent=2))
    profile_scenarios(directory, command, jobs)
    if len(list(directory.glob("*.hits"))) != len(scripts):
        raise RuntimeError("missing or colliding Lua traces")
    if {p.stem for p in directory.glob("*.hits")} != {p.stem for p in directory.glob("*.edges")}:
        raise RuntimeError("incomplete Lua branch traces")
    with (directory / "catalog.txt").open("w") as dest:
        invoke(tool("luajit"), TRACE, "--catalog", directory, *sorted(Path("lua").rglob("*.lua")), stdout=dest)


def profile_scenarios(directory, command, jobs):
    # Separate profiles distinguish outcomes requiring inconsistent snapshots
    # in this suite from outcomes also witnessed by other tests.
    common = [*command, "--no-tests=error", "--output-on-failure"]
    separate = "inconsistent_checkpoints"

    def run_group(name, *filters):
        env = dict(os.environ, LLVM_PROFILE_FILE=str(directory / (name + "-%p-%m.profraw")))
        invoke(*common, *filters, env=env)
        if not any(directory.glob(name + "-*.profraw")):
            raise RuntimeError("no native profiles for " + name)

    run_group("ordinary", "-E", f"^(contract_mutations|{separate})$", "-j", str(jobs))
    before = native_outcomes(directory, "ordinary")
    run_group("inconsistent", "-R", f"^{separate}$")
    combined = native_outcomes(directory, "strata")
    if before - combined:
        raise RuntimeError("native outcomes lost during profile merge")
    write_locations(directory, "inconsistent-checkpoint-only", combined - before)


def native_outcomes(directory, name):
    profiles = sorted(directory.glob("*.profraw"))
    if not profiles:
        raise RuntimeError("no native profiles")
    out = directory / (name + ".profdata")
    invoke(tool("llvm-profdata"), "merge", "-sparse", *profiles, "-o", out)
    library = directory.parent / ("libstrata.dylib" if sys.platform == "darwin" else "libstrata.so")
    result = subprocess.check_output([tool("llvm-cov"), "export", library, "-instr-profile=" + str(out),
                                      str(ROOT / "src")])
    if name == "strata":
        (directory / "native.json").write_bytes(result)
    files = json.loads(result)["data"][0]["files"]
    observed = set()
    for path, line, col, span, no, yes in native_sites(files, ROOT):
        if no:
            observed.add((path, line, col, span, "false"))
        if yes:
            observed.add((path, line, col, span, "true"))
    return observed


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("-j", type=int, default=2, choices=range(1, 9))
    parser.add_argument("--require-functions", action="store_true", help="fail on any unentered function or module")
    parser.add_argument("--require-decisions", action="store_true", help="fail if neither Lua outcome ran")
    parser.add_argument("--baseline", type=Path, help="fail on lost branch outcomes in unchanged sources")
    args = parser.parse_args()
    build = OUTPUT / "core"
    os.chdir(ROOT)
    with coverage_run(build) as directory:
        print(directory, flush=True)
        measure(directory, args)


def measure(directory, args):
    before = fingerprint()
    (directory / "sources.json").write_text(json.dumps(before, indent=2))
    check.verify(directory, tool("luajit"))
    instrument.prepare(directory)
    configure(directory, args.j)
    collect(directory, args.j)
    after = fingerprint()
    if before != after:
        changed = sorted(set(before.items()) ^ set(after.items()))
        raise RuntimeError("coverage inputs changed during run: " + changed[0][0])
    complete = report(directory)
    if args.baseline and not compare(args.baseline, directory):
        sys.exit("lost branch outcomes, see lost-branches.txt in " + str(directory))
    if args.require_decisions and (directory / "missed-lua-decisions.txt").stat().st_size:
        sys.exit("unevaluated Lua decisions found, see missed-lua-decisions.txt in " + str(directory))
    if args.require_functions and not complete:
        sys.exit("unentered code found, see coverage reports in " + str(directory))


if __name__ == "__main__":
    main()
