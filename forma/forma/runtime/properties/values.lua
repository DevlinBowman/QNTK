-- Resolve bindings once at mount. Each source cell knows its consumers so
-- a write can reach affected layout phases without scanning the entire tree.
local Properties = require("forma.authoring.properties")
local Layers = require("forma.runtime.rendering.layers")
local Motion = require("forma.runtime.presentation.motion")
local Invalidation = require("forma.geometry.invalidation")
local Regions = require("forma.runtime.interaction.regions")
local Values = {}

local function own_cell(rule, input)
    local cell = { value = rule.default, source = "default", uses = {} }
    if input then cell.value, cell.source = input.value, input.source end
    return cell
end

function Values.install(v)
    v.cells = {}
    for name, rule in pairs(v.node.rules) do
        local input = v.node.inputs[name]
        local cell
        if input and input.binding then
            cell = v.owner.cells[input.binding]
            if Properties.automatic(v.owner.node, input.binding, cell.source) then
                error(v.path .. "." .. name .. " measure cycle through automatic " .. input.binding)
            end
        else
            cell = own_cell(rule, input)
            if input and input.reference then
                local scope = v.tree.scope
                cell.value, cell.source = input.reference.default, "scope"
                if scope then scope:attach(input.reference, cell) end
            end
        end
        v.cells[name] = cell
        local use = { visit = v, field = name, index = #cell.uses + 1 }
        cell.uses[use.index] = use
        if input and input.binding then
            v.bindings = v.bindings or {}
            v.bindings[name] = use
        end
    end
end

function Values.cell(v, name)
    local cell = v.cells[name]
    if not cell then error(v.path .. "." .. tostring(name) .. " is an unknown property", 2) end
    return cell
end

function Values.presented(v, name)
    local cell = Values.cell(v, name)
    if cell.run and cell.run.elapsed == 0 then return cell.run.from end
    return cell.value
end

function Values.explain(v, name)
    local cell = Values.cell(v, name)
    local input = v.node.inputs[name]
    local info = { path = v.path .. "." .. name, value = cell.value, source = cell.source }
    if input and input.reference then info.reference = input.reference.path end
    local run = cell.run
    if run then
        info.value, info.presented = run.to, Values.presented(v, name)
        info.transition = { from = run.from, to = run.to, elapsed = run.elapsed, duration = run.spec.duration }
    else
        info.presented, info.terminal = cell.value, cell.terminal
    end
    if input and input.binding then
        info.source = "binding"
        info.parent = Values.explain(v.owner, input.binding)
    end
    return info
end

local function changes(v, name, cell, value)
    local input = v.node.inputs[name]
    if input and input.binding then
        error(v.path .. "." .. name .. " is bound to " .. v.owner.path .. "." .. input.binding, 3)
    end
    if cell.run then return cell.run.to ~= value end
    if cell.value ~= value then return true end
    return Properties.automatic(v.node, name, cell.source)
end

local function source_path(cell)
    local first = cell.uses[1]
    local input = first.visit.node.inputs[first.field]
    if input and input.reference and cell.source == "scope" then return input.reference.path end
    return first.visit.path .. "." .. first.field
end

function Values.appearance(cell, source)
    for _, use in ipairs(cell.uses) do
        local target = use.visit
        if target.node.draw and (not target.paint_reads or target.paint_reads[use.field]) then
            target.tree.presented = false
            Layers.invalidate(target, source or source_path(cell))
        end
        if target.node.projected then
            Layers.outer(target, source or source_path(cell))
            target.tree.presented = false
            local field = use.field
            if field == "offset_x" or field == "offset_y" or field == "scale" or field == "hit" then
                Regions.invalidate(target.tree)
            end
        end
    end
end

function Values.geometry(cell)
    local origin = cell.uses[1]
    local path = origin.visit.path .. "." .. origin.field
    local changes_geometry = false
    for _, use in ipairs(cell.uses) do
        if Invalidation.change(use.visit, use.field, path) then
            changes_geometry = true
        end
    end
    return changes_geometry
end

function Values.publish(v, name, cell, value)
    Values.appearance(cell, v.path .. "." .. name)
    local changes_geometry = Values.geometry(cell)
    if changes_geometry then v.tree.presented = false end
    local undo = v.tree.undo
    if changes_geometry and v.tree.root.geometry and not undo[cell] then
        undo[cell] = { value = cell.value, source = cell.source }
    end
    cell.value, cell.source = value, "instance"
end

function Values.set(v, name, value)
    assert(not v.tree.busy, v.path .. " cannot write during evaluation")
    local cell = Values.cell(v, name)
    assert(not cell.claim, v.path .. "." .. name .. " reserved for presentation")
    if not changes(v, name, cell, value) then
        if cell.source == "scope" then cell.source = "instance" end
        return
    end
    value = Properties.validate(v.node.rules[name], value, v.path .. "." .. name)
    local timing = v.node.transitions and v.node.transitions[name]
    if timing and Motion.start(v, name, cell, value, timing) then return end
    Values.publish(v, name, cell, value)
end

function Values.stop(v, name, settle)
    assert(not v.tree.busy, "cannot interrupt during evaluation")
    local cell = Values.cell(v, name)
    if not cell.run then return false end
    assert(cell.run.visit == v, "interrupt the binding source")
    local to = cell.run.to
    Motion.stop(v.tree, cell, settle and "settled" or "cancelled")
    if settle then Values.publish(v, name, cell, to) end
    return true
end

function Values.detach(v)
    for name, cell in pairs(v.cells or {}) do
        local input = v.node.inputs[name]
        if input and input.binding then
            local index = v.bindings[name].index
            local last = cell.uses[#cell.uses]
            cell.uses[index], last.index = last, index
            cell.uses[#cell.uses] = nil
        else
            if cell.users then cell.users[cell] = nil end
            Motion.stop(v.tree, cell, "retired")
        end
    end
end

return Values
