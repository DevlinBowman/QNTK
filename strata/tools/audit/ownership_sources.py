"""Route implementation files to review responsibilities, including helpers
and generated-object builders outside the public entry-point inventory."""
from pathlib import Path

# Paths are extensionless. Submodules inherit the closest declared owner.
SOURCES = {
    "Catalog": "include/strata src/api/admission src/api/catalog src/api/records src/api/routes src/catalog/model lua/standard lua/symbol lua/native_text lua/records lua/standard/definitions lua/standard/symbols",
    "Actions": "src/catalog/ability src/catalog/admit src/runtime/execute lua/standard/definition lua/standard/definition_support",
    "Checks": "src/catalog/error src/runtime/diagnostic lua/analysis lua/diagnostics lua/compile_reports lua/progress lua/admission lua/authoring",
    "Expressions": "src/catalog/blocks src/catalog/compile src/catalog/compiler src/catalog/instructions src/runtime/evaluate src/runtime/step lua/author",
    "Session": "src/api/session src/api/boundary src/session lua/strata lua/checkpoints",
    "State": "lua/query_result src/api/query src/api/search src/runtime/world src/runtime/state src/runtime/storage/edits src/runtime/storage/snapshot",
    "History": "src/catalog/history src/api/retention src/runtime/storage/archive lua/history lua/retention src/api/recent src/runtime/history src/runtime/events src/runtime/storage/history lua/standard/history lua/standard/reduction",
    "Lineage": "src/runtime/context", "Publication": "src/runtime/publication",
    "Transactions": "src/runtime/transaction src/api/interaction lua/interaction",
    "Containers": "src/runtime/storage/membership lua/standard/membership",
    "Relations": "lua/standard/membership/attachment",
    "Corrections": "src/catalog/takeback src/runtime/takeback src/runtime/replay lua/standard/takeback",
    "Preview": "src/api/lookup_cache src/api/decisions lua/decisions",
    "Audience": "lua/player lua/viewer lua/viewer_input lua/visible_references",
    "Queue": "src/runtime/work src/runtime/work_history src/runtime/work_links src/runtime/pending lua/standard/pending lua/standard/pending_actions lua/standard/prefabs",
    "Collections": "src/runtime/collections lua/sequence lua/standard/collections",
    "Targets": "src/runtime/selection lua/standard/targets",
    "Language": "lua/prose", "Authoring": "lua/standard/authoring lua/inputs lua/standard/content lua/standard/context lua/standard/input_mapper lua/standard/semantics",
    "Outcomes": "src/catalog/grouping src/runtime/grouping lua/standard/consequences lua/standard/measurement lua/standard/outcomes lua/standard/outcome_groups lua/standard/outcome_adapters",
    "Policies": "lua/standard/rulebook lua/standard/permission lua/standard/precedence lua/standard/redirect",
    "Program": "lua/standard/program", "Objects": "lua/standard/creation", "Visits": "lua/standard/presence",
    "Grid": "lua/standard/membership/grid lua/standard/space lua/standard/spatial",
    "Pattern": "lua/standard/space/pattern lua/standard/space/patterns lua/standard/space/offset_range",
    "Movement": "lua/standard/space/movement lua/standard/membership/placement",
    "Players": "lua/standard/participants lua/standard/successor", "Victory": "lua/standard/match",
    "Turns": "lua/standard/clock lua/standard/time",
    "Schedules": "lua/standard/time/duration lua/standard/time/expiration lua/standard/time/schedule",
    "Windows": "lua/standard/priority", "Timing": "lua/standard/timing",
    "Copies": "lua/standard/selection/retarget lua/standard/timing/copies lua/standard/timing/transfer",
    "Signals": "lua/standard/reactions lua/standard/timing/channel lua/standard/timing/scheduler lua/standard/timing/events lua/standard/timing/evidence lua/standard/timing/owner_order lua/standard/timing/capture",
    "Admission": "lua/standard/resolution lua/standard/timing/admission lua/standard/timing/resolution lua/standard/timing/operation",
    "Declaration": "lua/standard/declaration", "Choices": "lua/standard/selection",
    "Filters": "lua/standard/selection/filter lua/standard/selection/pending_filters",
    "Random": "lua/standard/selection/sample", "Distribution": "lua/standard/distribution",
    "Payment": "lua/standard/payment", "Debts": "lua/standard/obligation lua/standard/payment/resolution",
    "Balances": "lua/standard/quantity lua/standard/resource", "Limits": "lua/standard/allowance lua/standard/once",
    "Allocation": "lua/standard/allocation", "Watches": "lua/standard/watch lua/standard/watch_snapshot",
    "Standing": "lua/standard/traits lua/standard/modifiers",
    "Proposals": "lua/standard/replacement lua/standard/timing/replacements lua/standard/veto",
    "Prevention": "lua/standard/prevention lua/standard/occurrence_prevention",
    "Conditions": "lua/standard/condition", "Treatment": "lua/standard/settlement",
}


def sources(root, owners):
    assigned = {key: [] for key in owners}
    for directory in ("src", "include", "lua"):
        for path in sorted((root / directory).rglob("*")):
            if path.suffix not in {".c", ".h", ".cpp", ".hpp", ".lua"}:
                continue
            name = path.relative_to(root).with_suffix("")
            # The standard aggregator only owns its own file. New families need review.
            route = next((key for key in (name, *name.parents)
                          if str(key) in owners and (key == name or key != Path("lua/standard"))), None)
            if route is None:
                raise ValueError(f"Unreviewed implementation {name}")
            assigned[str(route)].append(path.relative_to(root))
    unused = [key for key, matches in assigned.items() if not matches]
    if unused:
        raise ValueError(f"Stale source routes {unused}")
    return {path: owners[key] for key, files in assigned.items() for path in files}
