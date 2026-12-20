-- Explain supported declarations from their standard contract and compiled
-- requirement evidence. Never infer a program's role by splitting its name.
local zoneRoles = {
    members = "Lists the members of the owner's %s.",
    owners = "Lists the owners whose %s contains this member.",
    contains = "Checks whether the owner's %s contains this member.",
    assigned = "Checks whether this member is already assigned in the %s exclusivity group.",
    add = "Adds a member to the owner's %s after the admission checks pass.",
    remove = "Removes a member from the owner's %s after the removal checks pass.",
    entered = "Records which member entered the owner's %s.",
    left = "Records which member left the owner's %s.",
}

local function zones(records, definitions)
    local actions = {}
    for id, symbol in pairs(records.Symbol or {}) do
        local contract = symbol.contract
        local zone = records.Zone and records.Zone[symbol.name]
        if symbol.kind == "Zone" and zone and contract and contract.owner and contract.add then
            for role, pattern in pairs(zoneRoles) do
                local name = contract[role]
                local def = definitions[name]
                if def then
                    local label = role == "assigned" and contract.exclusive or symbol.name
                    def.Purpose = pattern:format(label)
                end
            end
            local membership = {field = zone.field, contains = contract.contains, exclusive = contract.exclusive}
            actions[contract.add] = membership
            if contract.remove then actions[contract.remove] = membership end
        end
    end
    return actions
end

local function operand(expr, op, index)
    if type(expr) ~= "table" or expr.op ~= op then return end
    return expr.inputs and expr.inputs[index or 1]
end

local function requirement(d, source, zone)
    local action, parameter = source.action, source.parameter
    local step = d.body and d.body[1]
    local expr = operand(step, "return")
    if source.concept and parameter then
        return ("Checks that %s is a %s before %s."):format(parameter, source.concept, action)
    end

    local field = operand(operand(expr, "lt"), "count")
    local limit = operand(expr, "lt", 2)
    local owner = operand(field, "get")
    if type(owner) == "table" and owner.op == "arg" and type(limit) == "number" then
        return ("Checks that the %s's %s has fewer than %d members before %s."):format(
            owner.name, field.name, limit, action)
    end

    if zone and type(expr) == "table" then
        local negative = operand(expr, "not")
        local test = negative or expr
        if type(test) == "table" and test.op == "assigned" and negative and test.name == zone.field then
            return ("Checks that the member is free in the %s exclusivity group before %s."):format(
                zone.exclusive, action)
        end
        if type(test) == "table" and test.op == "call" and zone.contains and test.name == zone.contains then
            local state = negative and "absent from" or "present in"
            return ("Checks that the member is %s the owner's %s before %s."):format(state, zone.field, action)
        end
    end
    local subject = parameter and " on " .. parameter or ""
    return ("Tests the %s requirement%s for %s."):format(source.requirement, subject, action)
end

return function(spec, definitions)
    local actions = zones(spec.records or {}, definitions)
    for _, d in ipairs(spec.definitions) do
        local def, source = definitions[d.name], d.source
        if d.decisionFor then
            def.action = d.decisionFor
            def.Purpose = "Checks whether " .. d.decisionFor .. " is allowed without performing it."
        elseif type(source) == "table" and source.action and source.requirement then
            def.action = source.action
            def.requirement = source.requirement
            def.parameter = source.parameter
            def.Purpose = requirement(d, source, actions[source.action])
        end
    end
end
