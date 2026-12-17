-- Preserve the declared seat and controller kind across binding changes.
-- Only replacement can change the controller, and spectator scope stays fixed.
local Channel = require("porta.authority.channel")
local Participant = {}
Participant.__index = Participant

function Participant:release()
    local client = self.client
    if self.channel then self.channel:release() end
    self.channel, self.client, self.reservation = nil, nil, nil
    if client then
        self.releasing = true
        client:close()
        self.releasing = nil
    end
end

function Participant:replace(controller)
    if self.releasing then return nil, "disconnecting" end
    local kind = controller.kind
    assert(kind == "human" or kind == "bot" or kind == "spectator", "expected a participant")
    if kind == "bot" then assert(type(controller.choose) == "function", "supply a controller") end
    local fallback = controller.fallback
    if fallback then
        assert(kind == "human" and fallback.kind == "bot" and type(fallback.choose) == "function",
            "expected a fallback bot for a human seat")
    end
    if self.kind then
        assert((self.kind == "spectator") == (kind == "spectator"), "cannot change spectator scope")
    end
    self:release()
    self.fallback = fallback and { kind = "bot", choose = fallback.choose } or nil
    self.kind = kind
    self.choose = kind == "bot" and controller.choose or nil
    return true
end

function Participant.new(seat, controller)
    assert(type(seat) == "string" or type(seat) == "number", "expected a named or numbered seat")
    local slot = setmetatable({ seat = seat }, Participant)
    slot:replace(controller)
    return slot
end

function Participant:bind(host, notify, held)
    if self.reservation and self.reservation ~= held then return nil, "seat reserved" end
    if self.releasing then return nil, "disconnecting" end
    assert(not notify or type(notify) == "function", "expected a change receiver")
    self:release()
    local channel = Channel.new(self.seat, self.kind == "spectator", notify, held)
    self.channel = channel
    return function(message)
        if self.channel ~= channel then return nil, "disconnected" end
        return channel:exchange(host, message)
    end
end

function Participant:inspect()
    local record = { kind = self.kind }
    if self.fallback then record.fallback = self.fallback.kind end
    if self.reservation then
        record.reservation = { binding = self.reservation.binding, expires = self.reservation.expires }
    end
    if self.channel then record.connection = self.channel:inspect() end
    return record
end

return Participant
