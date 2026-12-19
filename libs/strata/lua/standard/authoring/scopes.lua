-- Arrange existing public families by the work an author wants to do.
-- Each family contributes its own functions, including future additions.
local scopes={
    {"Authoring","Name concepts, rules and actions. Declare inputs, bind symbols and install content.",
        "Concept Thing Rule Action Parameter Options Definitions Symbols Content"},
    {"Operations","Compose commands, queries, facts, permissions and procedures into a rulebook.",
        "Definition Rulebook compose"},
    {"State","Create subjects, track presence and traits, and constrain quantities and resources.",
        "Creation Presence Condition Traits Quantity Resource Allocation Modifiers"},
    {"Collections","Relate subjects, attach them, transfer members between zones, shuffle and distribute.",
        "Relationship Attachment Zone transfer Distribution Prefabs.deal"},
    {"Space","Describe grids, offsets, ranges and patterns. Move, place or exchange occupants.",
        "Space"},
    {"Turns","Choose participants, pass priority, limit actions and determine match results.",
        "Participants Priority Allowance Once Match Prefabs.lastStanding Prefabs.scoreVictory"},
    {"Time","Advance clocks, schedule work and expire effects.",
        "Time"},
    {"Choices","Filter candidates, select targets, confirm choices and retarget.",
        "Selection Targets"},
    {"Costs","Declare actions, link costs, reserve resources and inspect payment receipts.",
        "Declaration Payment"},
    {"Execution","Order pending work, run programs, copy actions and resolve queues or stacks.",
        "Timing Pending Program Prefabs.queue Prefabs.stack"},
    {"Intervention","Watch occurrences, dispatch reactions, replace, prevent or veto proposed changes.",
        "Bindings WatchSnapshot Reactions replacement Prevention Veto"},
    {"Consequences","Declare consequences and reconsider mandatory rules until the state settles.",
        "Consequence Settlement"},
    {"Inspection","Read history, expose decisions to players and define takeback scopes.",
        "History View Route Takeback"},
}

local byFamily={}
for index,scope in ipairs(scopes) do
    for family in scope[3]:gmatch("%S+") do
        assert(not byFamily[family],"duplicate standard family "..family)
        byFamily[family]=index
    end
end

local function locate(path)
    local index=byFamily[path] or byFamily[path:match("^[^.]+")]
    assert(index,"missing standard scope for "..path)
    local scope=scopes[index]
    return scope[1],scope[2],index
end

return locate
