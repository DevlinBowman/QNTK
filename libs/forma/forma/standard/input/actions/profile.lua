-- Bind one named intent across devices. A game overrides just the device
-- lists it cares about and can add its own named intents.
local gamepadKey = require("forma.standard.input.gamepad")
local Profile = {}
local defaults = {
    up={keyboard={"up"}},down={keyboard={"down"}},
    left={keyboard={"left"}},right={keyboard={"right"}},
    next={keyboard={"tab"}},previous={},
    accept={keyboard={"return","kpenter","space"},mouse={1},touch={"contact"},gamepad={"x"}},
    cancel={keyboard={"escape"},mouse={2}},
}

local function assignments(device,overrides)
    local map = {}
    for intent,keys in pairs(overrides) do
        for _,key in ipairs(keys[device] or {}) do
            assert(not map[key],"duplicate "..device.." binding for "..tostring(key))
            map[key] = intent
        end
    end
    for intent,keys in pairs(defaults) do
        if not (overrides[intent] and overrides[intent][device]) then
            for _,key in ipairs(keys[device] or {}) do map[key] = map[key] or intent end
        end
    end
    return map
end

function Profile.new(options)
    local spec = options or {}
    local bindings = spec.bindings or {}
    local self = {
        delay=spec.delay or .35,interval=spec.interval or .105,
        threshold=spec.threshold or .55,release=spec.release or .32,
        hold=spec.hold or .35,drag=spec.drag or 8,stick=spec.stick or "left",
        keyboard=assignments("keyboard",bindings),
        gamepad=assignments("gamepad",bindings),
        mouse=assignments("mouse",bindings),
        touch=assignments("touch",bindings),
    }
    local standard = assignments("keyboard",{})
    for _,button in ipairs({"dpup","dpdown","dpleft","dpright","a","b"}) do
        local key = gamepadKey(button)
        local intent = self.keyboard[key] or standard[key]
        if not (bindings[intent] and bindings[intent].gamepad) then
            self.gamepad[button] = self.gamepad[button] or intent
        end
    end
    assert(self.stick=="left" or self.stick=="right","expected left or right stick")
    assert(self.threshold<=1 and self.threshold>self.release and self.release>=0,"invalid stick thresholds")
    assert(self.delay>=0 and self.interval>0 and self.hold>0,"invalid input timing")
    return self
end

return Profile
