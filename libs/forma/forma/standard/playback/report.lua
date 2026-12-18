-- Snapshot current prerequisites and poses on demand. Terminal handles keep
-- identity and outcome, while completed graphs leave the player's indices.
local Timeline = require("forma.standard.playback.execution.timeline")

local function describe(p, node)
    local item = node.item
    local info = { order = node.order, kind = item.kind, definition = item.definition,
        target = item.target, pending = node.pending, due = node.due }
    if node.pending > 0 then info.blocked = "dependency"
    elseif item.kind == "view" then info.blocked = "presentation"
    elseif item.kind == "wait" then info.blocked = item.name end
    if item.spec then
        info.clock = item.spec.clock
        if node.anchor then
            info.elapsed = Timeline.elapsed(p, node)
            if p.rates[info.clock] == 0 then info.blocked = "paused" end
        end
        info.pose = {}
        for field in pairs(item.spec.initial or {}) do info.pose[field] = item.target:presented(field) end
    end
    return info
end

return function(run)
    local report = { id = run.id, owner = run.owner, occurrence = run.occurrence,
        status = run.status, lane = run.key, nodes = {} }
    if run.status == "queued" then report.blocked = "lane" end
    for _, node in ipairs(run.nodes or {}) do
        if not node.done then report.nodes[#report.nodes + 1] = describe(run.player, node) end
    end
    return report
end
