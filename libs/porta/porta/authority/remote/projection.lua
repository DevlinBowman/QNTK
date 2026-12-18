-- Build a full checkpoint on entry or recovery. Delta requests can reuse
-- only the acknowledged private baseline of this exact attachment.
local Data = require("porta.data")

local function recovery(channel, request)
    if not request.pending then return { status = "current" } end
    if channel.last and Data.same(channel.last, request.pending) then
        return { status = "accepted", receipt = channel.receipt }
    end
    return { status = "unconfirmed" }
end

return function(host, channel, request, reply)
    if request.recover then reply.recovery = recovery(channel, request) end
    local interval = host.policy.checkpoint
    if not interval or not request.delta then return end
    local previous = channel.baseline
    local data = reply.value
    local generation = host.generation
    if previous and not request.recover and previous.generation == request.base
        and generation - previous.full < interval then
        local ok, operations = pcall(host.patch.diff, previous.value, data)
        if ok and operations then
            reply.base, reply.patch, reply.value = request.base, operations, nil
        end
    end
    channel.baseline = { value = Data.copy(data), generation = generation,
        full = reply.patch and previous.full or generation }
end
