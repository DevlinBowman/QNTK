-- Count distinct visual contexts delivered by the fixed meter path. Holding
-- the tables distinguishes identity only. This is not a memory or timing test.
local F = require("forma")
local seen, draws, contexts = {}, 0, 0
local Recorder = F.visual {
    properties = { value = 1 },
    draw = function(context)
        draws = draws + 1
        if not seen[context] then contexts = contexts + 1 end
        seen[context] = true
    end,
}

love = { graphics = require("tests.support.graphics.recorder")() }
local ui = F.new()
ui:mount(F.meter { parts = { bar = F.replace(Recorder) } })
for i = 1, 120 do ui:draw() end
print("draws", draws, "distinct visual contexts", contexts)
