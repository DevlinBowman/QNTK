-- Retire all cached pages before anyone can read again. Each peer gets only
-- its own binding and the new generation. The sender learns both in its reply.
return function(host, origin)
    host.generation = host.generation + 1
    local recipients = {}
    for _, seat in ipairs(host.order) do
        local channel = host.slots[seat].channel
        if channel then
            channel.page = nil
            if channel ~= origin and channel.started and channel.notify then
                recipients[#recipients + 1] = channel
            end
        end
    end
    host.publishing = true
    for _, channel in ipairs(recipients) do
        if channel.notify then
            local change = { version = 1, kind = "invalidate",
                binding = channel.binding, generation = host.generation }
            if channel.epoch > 1 then change.epoch = channel.epoch end
            local ok, problem = pcall(channel.notify, change)
            if not ok and host.diagnostic then pcall(host.diagnostic, "notify", problem) end
        end
    end
    host.publishing = nil
end
