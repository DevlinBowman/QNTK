-- Reserve a set of properties and visibility holds for a presentation owner.
-- Only this bridge resolves public visits or touches runtime cells.
local Handles = require("forma.foundation.handles")
local Values = require("forma.runtime.properties.values")
local Layers = require("forma.runtime.rendering.layers")
local Properties = require("forma.authoring.properties")
local methods = {}
local wrap, read = Handles.family("Forma presentation lease", methods)
local Lease = {}

local function visibility(v, delta)
    v.holds = (v.holds or 0) + delta
    if v.holds == 0 or v.holds == 1 and delta > 0 then
        v.tree.presented, v.tree.picks = false, nil
        Layers.outer(v)
    end
end

local function check(v, name, value)
    local cell = Values.cell(v, name)
    assert(not (v.bindings and v.bindings[name]), v.path .. "." .. name .. " is bound")
    assert(not cell.run, v.path .. "." .. name .. " has a transition")
    return Properties.validate(v.node.rules[name], value, v.path .. "." .. name)
end

local function prepare(tree, spec, resolve)
    local lease = { tree = tree, visits = {}, hidden = {}, cells = {}, retire = spec.retire }
    local function visit(handle)
        local v = resolve(handle)
        assert(v.tree == tree, "presentation requires a visit from this UI")
        lease.visits[handle] = v
        return v
    end
    visit(spec.owner)
    for _, target in ipairs(spec.targets or {}) do visit(target) end
    for _, target in ipairs(spec.hide or {}) do lease.hidden[visit(target)] = true end
    for _, output in ipairs(spec.outputs or {}) do
        local v = visit(output.target)
        for name, value in pairs(output.values) do
            check(v, name, value)
            local cell = v.cells[name]
            assert(not cell.claim or spec.group and cell.claim.group == spec.group,
                v.path .. "." .. name .. " already reserved")
            lease.cells[cell] = lease.cells[cell] or cell.claim or { group = spec.group, count = 0 }
        end
    end
    return lease
end

function Lease.new(tree, spec, resolve)
    assert(not tree.busy, "cannot reserve during evaluation")
    assert(spec.retire == nil or type(spec.retire) == "function", "expected retirement callback")
    tree.busy = "reserving"
    local ok, lease = pcall(prepare, tree, spec, resolve)
    tree.busy = nil
    if not ok then error(lease, 0) end
    for cell, claim in pairs(lease.cells) do
        cell.claim, claim.count = claim, claim.count + 1
    end
    for _, v in pairs(lease.visits) do
        v.leases = v.leases or {}
        v.leases[lease] = true
    end
    return wrap(lease)
end

local function live(self)
    local lease = read(self)
    assert(lease.tree, "released presentation lease")
    assert(not lease.tree.busy, "cannot publish during evaluation")
    return lease
end

function methods:activate()
    local lease = live(self)
    assert(not lease.active, "already active")
    for cell, claim in pairs(lease.cells) do
        assert(not claim.writer, "property already has an active writer")
    end
    for _, claim in pairs(lease.cells) do claim.writer = lease end
    for v in pairs(lease.hidden) do visibility(v, 1) end
    lease.active = true
end

local function stage(lease, batch)
    local staged = {}
    for target, fields in pairs(batch) do
        local v = assert(lease.visits[target], "unreserved visit")
        local values = {}
        for name, value in pairs(fields) do
            assert(lease.cells[v.cells[name]], "unreserved property")
            values[name] = check(v, name, value)
        end
        staged[target] = values
    end
    return staged
end

local function evaluate(lease, batch, sample, ...)
    if sample then batch = { [batch] = sample(...) } end
    return stage(lease, batch)
end

function methods:publish(input, sample, ...)
    local lease = live(self)
    assert(lease.active, "inactive presentation lease")
    local tree = lease.tree
    tree.busy = "sampling"
    local ok, batch = pcall(evaluate, lease, input, sample, ...)
    tree.busy = nil
    if not ok then error(batch, 0) end
    local changes = 0
    for target, fields in pairs(batch) do
        local v = lease.visits[target]
        for name, value in pairs(fields) do
            local cell = v.cells[name]
            if cell.value ~= value or Properties.automatic(v.node, name, cell.source) then
                Values.publish(v, name, cell, value)
                changes = changes + 1
            end
        end
    end
    return changes
end

local function release(lease)
    for _, v in pairs(lease.visits) do v.leases[lease] = nil end
    for cell, claim in pairs(lease.cells) do
        if claim.writer == lease then claim.writer = nil end
        claim.count = claim.count - 1
        if claim.count == 0 then cell.claim = nil end
    end
    if lease.active then
        for v in pairs(lease.hidden) do visibility(v, -1) end
    end
    for key in pairs(lease) do lease[key] = nil end
end

function methods:release()
    if read(self).tree then release(live(self)) end
end

function Lease.retire(v)
    while v.leases and next(v.leases) do
        local lease = next(v.leases)
        local notify = lease.retire
        release(lease)
        if notify then notify() end
    end
end

return Lease
