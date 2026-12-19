"""Expose alternate lookup paths by reference, keeping one signature per public call."""
from collections import defaultdict


def members(target, paths, source):
    groups = defaultdict(list)
    for path, name in sorted(paths):
        parent, _, key = path.rpartition(".")
        groups[parent].append((key, name))
    for parent, entries in sorted(groups.items()):
        group = f"{target}.{parent}" if parent else target
        if parent:
            yield f"{group} = {{}}"
        for key, name in entries:
            yield f"{group}.{key} = {source}.{name}"


def namespace(scope, paths):
    """Space and Time retain grouped spellings alongside their direct names."""
    aliases = [(path[len(scope) + 1:], name) for path, name in paths if path.startswith(scope + ".")]
    if not aliases:
        return []
    lines = ["", f"---@class Strata{scope}Namespace: StrataStd{scope}", "local scope = {}"]
    lines.extend(members("scope", aliases, "scope"))
    if scope == "Space":
        lines.extend(["---@type string", "scope.movement.params = nil"])
    return lines


def grouped(direct, scopes):
    # StrataGrouped retains the implementation types of other legacy modules.
    families = {"Symbols", "Parameter", "Definition", "Rulebook", "Content"}
    for item in direct.values():
        family = item.path.partition(".")[0]
        if family not in scopes and (family in families or item.path == "compose"):
            yield item.path, item.name
