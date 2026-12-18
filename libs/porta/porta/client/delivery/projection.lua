-- Keep the patch baseline separate from mutable UI records. A missing or
-- unusable baseline forces the next read to request a full checkpoint.
local Data = require("porta.data")
local Projection = {}

function Projection.request(link, request)
    if not link.options.patch then return end
    request.delta = true
    request.base = link.baseline and link.baseline.generation
end

function Projection.expand(link, request, response)
    if not response.patch then return response.value end
    local base = link.baseline
    link.baseline = nil
    if request.recover or not base or request.base ~= response.base or base.generation ~= response.base then
        return nil, "checkpoint required"
    end
    local ok, value = pcall(link.options.patch.apply, base.value, response.patch)
    if not ok or not value then return nil, "checkpoint required" end
    return value
end

function Projection.install(link, response, value)
    local epoch = response.epoch or 1
    link.binding, link.generation, link.epoch = response.binding, response.generation, epoch
    if not link.current or link.current.generation ~= response.generation then
        link.current = { revision = value.state.revision, generation = response.generation }
    end
    if link.options.patch then
        link.baseline = { generation = response.generation, value = Data.copy(value) }
    end
end

return Projection
