"""Check the design audit against the live engine API without loading any game.
A route proves that a call has a review owner. It grants no behavioral credit.
"""
from argparse import ArgumentParser
from collections import Counter, defaultdict
from pathlib import Path
import re
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from api_map.catalog import inventory, ROOT
from audit.ownership_sources import SOURCES, sources

REPORT = ROOT / "engineering/audit/ownership-matrix.md"


def assign(groups):
    """Match a documented family at a name boundary, rejecting ambiguous routes."""
    routes = {}
    for owner, names in groups.items():
        for name in names.split():
            if name in routes:
                raise ValueError(f"Duplicate owner for {name}")
            routes[name] = owner
    return routes


# A public name may serve other mechanics too. Assign its primary guarantee once.
STANDARD = assign({
    "Audience": "Route View",
    "Catalog": "compose Definitions Symbols",
    "Authoring": "Action Concept Thing Parameter Options Rule",
    "History": "History Time.period", "Objects": "Creation", "Visits": "Presence",
    "Containers": "Zone transfer Prefabs.deal", "Relations": "Relationship Attachment",
    "Grid": "Space.grid Space.neighbors Space.traversal Space.range Space.within",
    "Pattern": "Space.matchGrid Space.offset Space.offsets Space.at Space.contains Space.displacement Space.offsetRange Space.pattern Space.patterns Space.project",
    "Movement": "Space.movement", "Corrections": "Takeback",
    "Players": "Participants", "Victory": "Match Prefabs.lastStanding Prefabs.scoreVictory",
    "Turns": "Time.clock Time.choice Time.preview Time.transition",
    "Schedules": "Time.duration Time.expiration Time.schedule",
    "Windows": "Priority", "Queue": "Prefabs.queue Prefabs.stack Pending",
    "Copies": "Timing.copies Timing.transfer Selection.Retarget",
    "Admission": "Timing.operation Timing.admit Timing.request Timing.resolve Timing.resolver Timing.inspectAdmission",
    "Signals": "Timing.activation Timing.capture Timing.channel Timing.scheduler Timing.resolving Timing.earning Timing.events Timing.inspect Timing.inspectCapture Timing.lapse Timing.source Reactions",
    "Timing": "Timing.define Timing.allowed Timing.library",
    "Standing": "Timing.members Timing.sources Modifiers Traits",
    "Proposals": "replacement Timing.remaining Timing.replacements Timing.transform Veto",
    "Program": "Program", "Watches": "Bindings WatchSnapshot",
    "Treatment": "Consequence Settlement", "Conditions": "Condition",
    "Filters": "Selection.filter Selection.selector Selection.candidates Selection.world Selection.any Selection.none Selection.all Selection.count Selection.did Selection.without",
    "Choices": "Selection.choose Selection.compile Selection.confirm Selection.define Selection.from Selection.may Selection.options Selection.pick Selection.requireOne",
    "Targets": "Targets", "Declaration": "Declaration", "Distribution": "Distribution",
    "Limits": "Allowance Once", "Balances": "Quantity Resource", "Allocation": "Allocation",
    "Debts": "Payment.Obligation Payment.Resolution Payment.inspectObligation Payment.inspectResolution",
    "Payment": "Payment.All Payment.Any Payment.Cost Payment.Operation Payment.Resource Payment.Selection Payment.events Payment.inspect Payment.inspectStep Payment.library Payment.link Payment.offers Payment.present Payment.pricing Payment.product Payment.products Payment.reversal",
    "Prevention": "Prevention",
})

AUTHORS = assign({
    "Expressions": "abs add and and_then arg assign between both constant discard div either eq finish let lt max min mul negate or original sub times var when",
    "Catalog": "body instructions lower visit", "Actions": "invoke dispatch routed amend guard test require_available finish_abilities",
    "Objects": "create retire created_since retired_since exists recover id ref live no_ref ref_items some_ref",
    "State": "get set changed entities has_value lookup lookup_pair",
    "Containers": "assigned has_member owners",
    "Collections": "align any append collect_events contains count each empty erase filter flat_refs group_heads group_key group_members index_events list map_refs merge_ids nth scan select_by take union unique unique_by",
    "Random": "sample shuffle", "Transactions": "atomic batch attempt permits mandatory deny",
    "Corrections": "retract", "History": "again cursor earlier latest opening at existed history history_by history_through seen last last_at events events_by event_count count_by empty_events is_event event_arg event_result",
    "Lineage": "anchor undertake packet_anchor ancestor caused_by action_of chain_of packet_of publisher results outcomes work_of",
    "Publication": "emit group_member group_of group_size publish publication together",
    "Players": "actor controller", "Choices": "choose chooser forced may offer offer_event prompt protected_choice report_choice request_event request_work waiting require_pool",
    "Targets": "selection_options distinct_options can_reserve",
    "Queue": "enqueue enqueue_by has_work matching matching_at owner owner_at pending pending_at queue queue_removal queue_revision queued queued_since removed_work resolve resolve_at work_at work_end work_is work_items work_position work_transition",
    "Copies": "copied_from copy copy_at copy_cancelled copy_pending copy_resolved handoff handoff_at retarget retarget_at rewrite rewrite_at transfer work_controller work_handoff",
    "Watches": "link linked linked_source linked_work withdraw withdraw_at",
    "Payment": "within_limits", "Treatment": "cancel cancel_at disposition expire_at stabilize terminate_pending",
    "Proposals": "veto", "Windows": "exclusive",
})

HOST = assign({
    "Filters": "filter",
    "Authoring": "Concept",
    "Corrections": "define_takeback",
    "Catalog": "create declare define_record describe destroy count export is_exported program defines has_record record record_keys route scope nonrecursive",
    "State": "at entities entity field find get query query_items", "Containers": "claim membership require_membership",
    "Checks": "check check_paths explore last_diagnostic diagnostic diagnostic_at error watch_progress",
    "Session": "close open fork restore restore_stream replay revision save save_stream save_to restore_from", "Random": "seed",
    "Transactions": "submit try_submit", "Audience": "expose project project_many projection_kind",
    "Preview": "probe probe_detailed viability clear_lookups lookup_stats",
    "Choices": "answer decline options pending pending_actor pending_kind pending_requirement pending_work try_answer try_decline",
    "Queue": "rank work work_issue work_state resolving resolving_work", "Copies": "work_control",
    "History": "history storage field_retention retention retention_count retention_at shared_rows argument entry event event_at event_position events events_by inputs inputsAt occurrence latest ancestry explain outcomes position read recent size",
    "Collections": "items list_item", "Lineage": "context event_context event_lineage event_packet packet_of packet_path event_work work_of",
    "Publication": "group_member", "Outcomes": "produces consequences",
})


def owner(module, name):
    if module == "lua.standard":
        path = name[2:]
        return STANDARD.get(path, STANDARD.get(path.rsplit(".", 1)[0]))
    if module == "lua.author":
        return AUTHORS.get(name[2:].strip('[]"'))
    if module in ("lua.strata", "include/strata.h"):
        return HOST.get(re.sub(r"^(s:|Engine\.|st_)", "", name))
    if module == "lua.standard.content":
        return "Outcomes" if name in {"C.measure","C.capture","C.occurrence"} else "Authoring"
    return {"lua.standard.definition": "Actions", "lua.standard.rulebook": "Policies",
            "lua.prose": "Language", "lua.viewer": "Audience", "lua.player": "Audience"}.get(module)


def calls():
    groups = defaultdict(list)
    for module, api in inventory().items():
        for name, (_, path, line) in api.items():
            domain = owner(module, name)
            if not domain:
                raise ValueError(f"Unreviewed API {module} {name}")
            groups[domain].append(f"{name}  {path}:{line}")
    return groups


DIMENSIONS = ("declaration", "execution", "inspection", "selection", "traversal", "history",
              "intervention", "preview", "lifetime", "attribution", "composition", "cost")


def assess(limits=None):
    reviewed = {}
    for line in REPORT.read_text().splitlines():
        if not line.startswith("| ") or line.startswith(("| Owner ", "| ---")):
            continue
        domain, title, matrix, witnesses, limit = map(str.strip, line.strip("|").split("|"))
        marks = matrix.strip("`").replace(" ", "")
        if domain in reviewed or len(marks) != len(DIMENSIONS) or set(marks) - set("DB?-") or not title or not limit:
            raise ValueError(f"Check row {domain}")
        paths = re.findall(r"\]\(([^)]+)\)", witnesses)
        if not paths or not all((REPORT.parent / path).is_file() for path in paths):
            raise ValueError(f"Missing evidence for {domain}")
        reviewed[domain] = marks
        if limits is not None:
            limits[domain] = limit
    return reviewed


def options():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--list", action="store_true", help="include individual public calls")
    parser.add_argument("--sources", action="store_true", help="include implementation paths")
    parser.add_argument("--gaps", choices=("all", *DIMENSIONS), nargs="?", const="all",
                        help="show bounded and unverified responsibilities by dimension")
    return parser.parse_args()


def gaps(reviewed, dimension):
    for i, name in enumerate(DIMENSIONS):
        if dimension not in ("all", name):
            continue
        for mark, label in (("?", "unverified"), ("B", "bounded")):
            owners = [key for key, marks in reviewed.items() if marks[i] == mark]
            if owners:
                print(f"{name} {label} ({len(owners)})  {', '.join(owners)}")


if __name__ == "__main__":
    args = options()
    limits = {}
    groups = calls()
    reviewed = assess(limits)
    files = sources(ROOT, assign(SOURCES))
    if set(files.values()) != set(reviewed):
        raise SystemExit(f"Check source coverage {set(files.values()) ^ set(reviewed)}")
    if groups.keys() != reviewed.keys():
        raise SystemExit(f"Review domains {sorted(groups.keys() ^ reviewed.keys())}")
    if args.gaps:
        gaps(reviewed, args.gaps)
    for domain, marks in reviewed.items():
        if args.gaps == "all":
            if not (args.list or args.sources) or not set(marks).intersection("B?"):
                continue
        elif args.gaps and marks[DIMENSIONS.index(args.gaps)] not in "B?":
            continue
        print(f"{domain:14} {len(groups[domain]):3}   {marks}")
        if args.gaps:
            print("  " + limits[domain])
        if args.sources:
            for path in sorted(path for path, owner in files.items() if owner == domain):
                print(f"  {path}")
        if args.list:
            for call in sorted(groups[domain]):
                print(f"  {call}")
    counts = Counter("".join(reviewed.values()))
    print(f"{len(reviewed)} owners, {len(files)} source files, {sum(map(len, groups.values()))} callable entries, {dict(counts)}")
