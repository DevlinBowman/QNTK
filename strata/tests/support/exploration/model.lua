-- Enumerate candidate inputs for the five-stone fixture. Strata evaluates
-- each attempt and the game's own query tells the verifier when to stop.
local function model(branch)
    local actor = branch:get(3, "marker")
    local commands = {}
    for amount = 1, 2 do
        commands[amount] = { actor = actor, command = "Take", args = { amount } }
    end
    return { actors = { 1, 2 }, commands = commands, terminal = branch:query(actor, "Finished", {}) == 1,
        complete = true, automatic = 0, wakeups = 0 }
end
return model, { requireTerminal = true, depth = 6 }
