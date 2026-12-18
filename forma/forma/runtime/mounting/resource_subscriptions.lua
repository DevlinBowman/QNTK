-- Tie public resource requests to the consuming visit and phase. The
-- supplied manager owns native objects and replacement policy.
local Invalidation = require("forma.geometry.invalidation")
local Layers = require("forma.runtime.rendering.layers")
local Resources = {}

local function subscribe(v, asset)
    local manager = assert(v.resources, "resource requires F.new { resources = ... }")
    local use = {}
    local function changed(metrics, reset)
        local tree = v.tree
        tree.presented = false
        if reset and tree.reset ~= reset then
            tree.reset = reset
            Layers.release(tree)
        end
        if metrics and use.measure then Invalidation.resize(v, v.path .. " asset revision") end
        if use.paint or use.measure then Layers.invalidate(v, v.path .. " asset revision") end
        if use.replay then Layers.outer(v) end
    end
    use.loan = manager:borrow(asset, changed, function() return v.tree.busy end)
    return use
end

function Resources.use(v, asset, phase)
    v.assets = v.assets or {}
    local use = v.assets[asset]
    if not use then
        use = subscribe(v, asset)
        v.assets[asset] = use
    end
    if phase == "measure" then
        v.tree.asset_changes = v.tree.asset_changes or {}
        v.tree.asset_changes[v] = true
        use.pending = true
    else
        use[phase] = true
    end
    return use.loan
end

function Resources.begin(v, phase)
    if phase == "measure" then
        if v.assets then
            v.tree.asset_changes = v.tree.asset_changes or {}
            v.tree.asset_changes[v] = true
            for _, use in pairs(v.assets) do use.pending = nil end
        end
        return
    end
    if not v.resources then return end
    if v.assets then
        for _, use in pairs(v.assets) do use[phase] = nil end
    end
    local name = phase .. "_borrow"
    if not v[name] then
        v[name] = function(asset)
            assert(v.tree and v.tree.busy == "paint", "expired resource context")
            return Resources.use(v, asset, phase)
        end
    end
    return v[name]
end

function Resources.finish(v)
    if not v.assets then return end
    for asset, use in pairs(v.assets) do
        if not (use.paint or use.measure or use.replay) then
            use.loan:release()
            v.assets[asset] = nil
        end
    end
end

-- Retain the previous metric sources until the entire layout succeeds.
function Resources.complete(tree, ok)
    if not tree.asset_changes then return end
    for v in pairs(tree.asset_changes) do
        for _, use in pairs(v.assets) do
            if ok then use.measure = use.pending end
            use.pending = nil
        end
        Resources.finish(v)
    end
    tree.asset_changes = nil
end

function Resources.detach(v)
    for _, use in pairs(v.assets or {}) do use.loan:release() end
    v.assets = nil
end

return Resources
