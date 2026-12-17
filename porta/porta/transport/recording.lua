-- Capture one participant's exchanges and incoming changes in delivery order.
-- Playback needs only this data and keeps changes separate from client requests.
local Data = require("porta.data")
local Recording = {}

function Recording.record(exchange)
    local events = {}
    local function capture(message)
        local request = Data.copy(message)
        local response, reason = exchange(message)
        events[#events + 1] = { request = request, response = Data.copy(response), reason = reason }
        return response, reason
    end
    local function change(notice)
        events[#events + 1] = { change = Data.copy(notice) }
    end
    return capture, events, change
end

function Recording.replay(events)
    local index = 1
    local function exchange(message)
        local event = events[index]
        if not event then return nil, "end of recording" end
        if not Data.same(event.request, message) then return nil, "unexpected recorded request" end
        index = index + 1
        return Data.copy(event.response), event.reason
    end
    local function advance(client)
        local event = events[index]
        if not event or not event.change then return false end
        index = index + 1
        return client:notify(Data.copy(event.change))
    end
    return exchange, advance
end

return Recording
