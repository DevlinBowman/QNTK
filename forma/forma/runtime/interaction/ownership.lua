-- Track focus and exclusive stream ownership for a visit. A capture token
-- can end only its own claim, even after a replacement uses the same stream.
local Handles = require("forma.foundation.handles")
local methods = {}
local wrap, read = Handles.family("Forma capture", methods)
local Ownership = {}
local Layers = require("forma.runtime.rendering.layers")

local function feedback(v, name)
    if v and v.reads_input then
        v.tree.presented = false
        Layers.invalidate(v, v.path .. "." .. name)
    end
end

local function check(tree, v)
    assert(tree and not tree.busy, "ownership requires an idle mounted UI")
    assert(v.tree == tree and not v.retired, "foreign or retired visit")
end

function Ownership.focus(tree, v)
    if v then check(tree, v) end
    assert(tree and not tree.busy, "cannot change focus during evaluation")
    if tree.focus == v then return end
    feedback(tree.focus, "focused")
    tree.focus = v
    feedback(v, "focused")
end

function Ownership.capture(tree, stream, v)
    check(tree, v)
    assert(type(stream) == "string" and stream ~= "", "expected a stream name")
    assert(not tree.captures[stream], "stream already captured")
    local claim = { stream = stream, owner = v, state = "held" }
    tree.captures[stream] = claim
    v.claims = (v.claims or 0) + 1
    if v.claims == 1 then feedback(v, "pressed") end
    return wrap(claim)
end

local function finish(claim, state, reason)
    if not claim.owner then return false end
    local tree = claim.owner.tree
    assert(not tree.busy, "cannot release capture during evaluation")
    tree.captures[claim.stream] = nil
    claim.owner.claims = claim.owner.claims - 1
    if claim.owner.claims == 0 and reason ~= "retired" then feedback(claim.owner, "pressed") end
    claim.owner, claim.state, claim.reason = nil, state, reason
    return true
end

function Ownership.retire(v)
    if v.tree.focus == v then v.tree.focus = nil end
    for _, claim in pairs(v.tree.captures) do
        if claim.owner == v then finish(claim, "cancelled", "retired") end
    end
end

function methods:release()
    return finish(read(self), "released")
end

function methods:cancel()
    return finish(read(self), "cancelled", "host")
end

function methods:status()
    local claim = read(self)
    return claim.state, claim.reason
end

return Ownership
