"""Test native contract witnesses against isolated, single-edit CMake builds."""

import argparse
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from faults import Fault
from run import ROOT, check_witness, substitute

selection = "src/runtime/selection.cpp"
choices = ("distinct_options", "payment_counts", "payment_choices", "payment_products")
pending = "src/runtime/pending.cpp"
replay = "src/runtime/replay.cpp"
correction = "src/runtime/takeback.cpp"
FAULTS = {
    "wrong-viewer": Fault("src/api/interaction.cpp", "stack.back().request.chooser != viewer",
        "viewer == 0", (), "private suspension", "priority_drain"),
    "stale-work-links": Fault("src/runtime/history/retire.cpp", "next.reindex_work();",
        "", (), "pending link", "transfer_history"),
    "biased-sample": Fault("src/runtime/collections.cpp", "while (world.random >= space - space % width);",
        "while (false);", (), "uniform tail rejection", "collection_limits"),
    "excess-pause": Fault("src/runtime/execute.cpp", "world.suspended.read().size() < 48",
        "world.suspended.read().size() <= 48", (), "Nest rejected", "execution_boundaries"),
    "wrong-claimant": Fault("src/runtime/storage/membership.cpp", "d.owner = id;",
        "d.owner = owner;", (), "Clash owner", "overlapping_membership"),
    "last-reason": Fault("src/runtime/step.cpp", "!s.back() && !feedback.status &&",
        "!s.back() &&", (), "first rejection", "diagnostics"),
    "reverse-ties": Fault("src/runtime/work.cpp", "i.value ? std::prev(it) : first",
        "!i.value ? std::prev(it) : first", ("rank_scale",), 's:query(1,"Settle.next",{})==target'),
    "negative-reservation": Fault(selection, "amount < 0 || usage.limit < usage.amount", "usage.limit < usage.amount",
        (), "reservation capacity", "capacity"),
    "ignore-copy-revision": Fault("src/runtime/work_history.cpp", "row.opens_work() ||",
        'row.kind == "enqueue" ||', (), "copy revised queue", "work_transitions"),
    "lost-outcome": Fault("src/runtime/work_history.cpp",
        "decision ? world.entry(decision).member : status", "decision ? Name(status) : status",
        (), "direct disposition", "work_transitions"),
    "rebound-list": Fault(replay, "size_t(input.args.at(i)) < lists", "size_t(input.args.at(i)) <= lists",
        (), "collection rebind", "replay"),
    "stale-backfill": Fault("src/runtime/storage/history.cpp", " || writes.count(field)", "",
        (), "backfilled field", "history_projection"),
    "implicit-all": Fault("src/catalog/history/plan.cpp",
        "if (!p.explicit_collections) p.published_only=p.compact();",
        "if (!p.explicit_collections) p.published_only=false;",
        (), "automatic expiration", "checkpoint_policy"),
    "rebound-identity": Fault(replay, " || t == Type::identity)", ")",
        (), "suffix reference id", "replay"),
    "stale-undo": Fault(replay, "(!pos || world.last(i.name)!=pos)", "!pos",
        (), "invalid correction Older", "replay"),
    "wrong-bucket": Fault("src/runtime/grouping.cpp", "return matching(world,f.locals.at(i.value),key);",
        "return key.back();", ("outcome_groups",), "matched bucket", "event_index"),
    "lost-effect": Fault(correction, "if (!x || !y) return x==y;",
        "if (!x || !y) return true;", ("retraction",), "surviving effects 1", "corrections"),
    "wrong-subject": Fault(correction, "return undo.subjects.at(field->second)==row.subject;",
        "return true;", ("retraction",), "permission 1", "corrections"),
    "pending-barrier": Fault(correction, "!world.queue.read().empty() || !world.suspended.read().empty()",
        "!world.suspended.read().empty()", ("retraction",), "open barrier Prepare", "corrections"),
    "private-signal": Fault(correction, "if (!scope.facts.count(row.name)) return false;",
        "continue;", ("retraction",), "permission 3", "corrections"),
    "fact-handles": Fault(correction,
        "if (!same_value(a,x.args.at(i),b,y.args.at(i),params[i].type)) return false;",
        "if (x.args.at(i)!=y.args.at(i)) return false;", ("decisions","retraction"),
        "list takeback admission", "takeback"),
    "wrap-order": Fault("src/api/decisions.cpp", "(diagnostics.count-1-offset)%8",
        "(std::min<size_t>(8,diagnostics.count)-1-offset)%8", ("progress","location_contract"),
        "ordered evidence", "diagnostics"),
    "aliased-write": Fault("src/runtime/history.cpp", "label(d.proposed,field.c_str());",
        'label(d.proposed,"");', ("location_contract",), "conflicting field", "exchange"),
    "optional-retirement": Fault("src/runtime/state.cpp", "type == Type::reference || type == Type::optional_reference",
        "type == Type::reference", ("optional_references",), "retirement blocked", "lineage"),
    "last-output": Fault("src/runtime/history.cpp", "? prior.after : prior.args.at(i.slot)",
        "? prior.before : prior.args.at(i.slot)", ("events","duration"), "last result", "lineage"),
    "optional-singleton": Fault(pending, 'if (i.member=="forced") settle_unique',
        'if (i.member=="forced" || i.allows_decline()) settle_unique',
        ("yield", "pending"), "optional waiting", "continuations"),
    "transfer-evidence": Fault(pending, "{waiting.chooser,next},waiting.id",
        "{next,next},waiting.id", ("yield", "pending"), "previous chooser", "continuations"),
    "transfer-origin": Fault(pending, "{waiting.chooser,next},waiting.id",
        "{waiting.chooser,next},0", ("yield", "pending"), "original request", "continuations"),
    "reused-event": Fault(replay, "reserve(copy,world.watermark);", "reserve(copy,copy.watermark);",
        ("occurrences", "retraction"), "fresh suffix", "continuations"),
    "rebound-answer": Fault(replay, 'check(!input.answer, "cannot rebind dependent answer");',
        "(void)input.answer;", ("retraction", "occurrences"), "dependent answer", "continuations"),
    "empty-demand": Fault(selection, "if (pools.empty()) return check_only;",
        "if (pools.empty()) return 0;", choices, "reservation possible", "reservations"),
    "duplicate-supply": Fault(selection, "if (result.size() < needed) return {};",
        "if (pool.size() < needed) return {};", choices, "reservation possible", "reservations"),
    "single-count": Fault(selection, "pools.insert(pools.end(),size_t(count),&items);",
        "pools.insert(pools.end(),1,&items);", choices, "reservation possible", "reservations"),
    "ignore-reassignment": Fault(selection, "if (it == owner.end() || flexible[it->second])",
        "if (it == owner.end())", choices, "reservation possible", "reservations"),
    "reverse-options": Fault(selection, "return check_only ? !result.empty()",
        "std::reverse(result.begin(),result.end()); return check_only ? !result.empty()",
        choices, "reservation options", "reservations"),
    "last-limit": Fault(selection, "usage.limit = std::min(usage.limit,limit);",
        "usage.limit = limit;", ("payment_capacity", "obligation_accounts"),
        "computed capacity", "accounts"),
}


def cmake(options, *args):
    result = subprocess.run(["cmake", *args], capture_output=True, text=True, timeout=options.timeout)
    if result.returncode:
        raise RuntimeError(f"build failed: {result.stdout[-1000:]} {result.stderr[-1000:]}")


def prepare(root):
    for folder in ("src", "include"):
        for path in (ROOT / folder).rglob("*"):
            if path.suffix in {".cpp", ".hpp", ".h"}:
                dest = root / path.relative_to(ROOT)
                dest.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(path, dest)
    return (ROOT / "CMakeLists.txt").read_text()


def build(options, root, cmakelists, name="control", fault=None):
    # Unique translation units and products prevent incremental builds from
    # serving the previous mutant on filesystems with coarse timestamps.
    if fault:
        source = root / fault.module
        variant = source.with_name(name + ".cpp")
        variant.write_text(substitute(source.read_text(), fault))
        if cmakelists.count(fault.module) != 1:
            raise ValueError(f"ambiguous build input: {fault.module}")
        cmakelists = cmakelists.replace(fault.module, variant.relative_to(root).as_posix())
    target = 'file(GENERATE OUTPUT "${CMAKE_BINARY_DIR}/library-$<CONFIG>.txt" CONTENT "$<TARGET_FILE:strata>")'
    product = f'set_target_properties(strata PROPERTIES OUTPUT_NAME "strata-{name}")'
    (root / "CMakeLists.txt").write_text("\n".join((cmakelists, product, target, "")))
    directory = root / "build"
    cmake(options, "-S", root, "-B", directory, "-DBUILD_TESTING=OFF", "-DCMAKE_BUILD_TYPE=Release")
    cmake(options, "--build", directory, "--config", "Release", "--target", "strata", "-j", "3")
    path = Path((directory / "library-Release.txt").read_text()).resolve(strict=True)
    if name not in path.stem:
        raise RuntimeError(f"wrong build product: {path}")
    return path


def audit(options, root):
    cmakelists = prepare(root)
    options.library = str(build(options, root, cmakelists))
    controls = set()
    detected = 0
    for name, fault in FAULTS.items():
        variant = build(options, root, cmakelists, name, fault)
        hit = check_witness(options, fault, controls, variant)
        detected += bool(hit)
        print(f"{name}: {hit or 'SURVIVED'}", flush=True)
    print(f"{detected}/{len(FAULTS)} detected, {len(controls)} clean controls")
    return int(detected != len(FAULTS))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lua", default="luajit")
    parser.add_argument("--timeout", type=int, default=180)
    parser.add_argument("--examples", action="store_true")
    with tempfile.TemporaryDirectory(prefix="strata-audit-") as directory:
        return audit(parser.parse_args(), Path(directory))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
        sys.exit(f"INCONCLUSIVE: {error}")
