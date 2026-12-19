-- Check correlation and freshness before a reply can change client state.
-- A retry may recover an older receipt without reopening that decision.
local Projection = require("porta.client.delivery.projection")
local Changes = require("porta.client.delivery.changes")

local function decision(link, response, data)
    local state = type(data) == "table" and data.state
    if type(state) ~= "table" or not state.revision or type(state.routes) ~= "table" then
        return nil, "invalid decision"
    end
    if link.current and link.current.generation == response.generation
        and link.current.revision ~= state.revision then return nil, "inconsistent revision" end
    return true
end

return function(link, request, response)
    if type(response) ~= "table" or response.version ~= 1 or response.id ~= request.id
        or not response.binding or (link.binding and response.binding ~= link.binding)
        or not Changes.validGeneration(response.generation) then
        return nil, "mismatched response"
    end
    local epoch = response.epoch or 1
    if not Changes.validGeneration(epoch) then return nil, "invalid attachment" end
    if request.recover then
        if epoch <= link.epoch then return nil, "stale attachment" end
    elseif link.epoch and epoch ~= link.epoch then
        return nil, "stale attachment"
    end
    if request.kind == "submit" then
        if response.retry then return nil, response.reason or "retry pending" end
        if not response.reason and not response.value then return nil, "missing receipt" end
        return true
    end
    if link.generation and response.generation < link.generation then return nil, "stale response" end
    if response.reason then return true end
    if request.kind == "read" then
        local data, reason = Projection.expand(link, request, response)
        local valid, problem = decision(link, response, data)
        if not valid then
            local retry = response.patch and request.base ~= nil and not request.recover
            return nil, reason or problem, nil, retry
        end
        return true, nil, data
    end
    if response.generation ~= request.generation then return nil, "stale response" end
    if response.value and response.value.revision and response.value.revision ~= request.revision then
        return nil, "stale response"
    end
    return true
end
