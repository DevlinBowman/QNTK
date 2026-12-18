-- Separate scheduling cost from traversing and compositing the same 120
-- retained layers. The sink records submissions without GPU or driver work.
local F = require("forma")
local Fixture = require("tests.support.graphics.text")
love = {}
local g = Fixture.graphics()
local submissions = 0
function g.draw() submissions = submissions + 1 end

local function build()
    local Label = F.text:extend { text = "Guard", font = Fixture.font(12) }
    local Card = F.layer:extend { transitions = { offset_x = F.transition { duration = 60 } } }
    local items = {}
    for i = 1, 120 do items[i] = F.key(tostring(i), Card { Label {} }) end
    local ui = F.new()
    local list = ui:mount(F.bake(F.column { children = items }))
    ui:draw()
    return ui, list
end

local function bench(active, draw)
    local ui, list = build()
    for i = 1, active do list:child(i):set("offset_x", 120) end
    local function frame()
        ui:advance(1/120)
        if draw then ui:draw() end
    end
    for _ = 1, 100 do frame() end
    local batches, before, count = {}, ui:stats(), submissions
    for i = 1, 40 do
        local start = os.clock()
        for _ = 1, 100 do frame() end
        batches[i] = (os.clock() - start) * 10000
    end
    table.sort(batches)
    local after = ui:stats()
    assert(after.samples - before.samples == active * 4000)
    assert(after.bakes == 120 and after.solves == 1 and after.paints == 120)
    assert(submissions - count == (draw and 480000 or 0))
    print(("%3d active, %-12s p50 %.3f us, p95 %.3f us, %d samples, %d composites")
        :format(active, draw and "advance+draw" or "advance", batches[20], batches[38],
            after.samples - before.samples, submissions - count))
    ui:release_bakes()
end

for _, active in ipairs { 0, 1, 120 } do
    bench(active, false)
    bench(active, true)
end
