-- Give the old face a visual lifetime independent of the new interactive
-- visit. Native and recorded tests share the exact same public composition.
local F = require("forma")
local T = require("tests.support.assertions")
local Tile = require("tests.support.applications.motion").tile

return function(api, inspect)
    local face = F.bake(Tile {})
    local ui, row = T.mount(F.row { F.key("A", face) })
    local p, old = F.player(ui), row:item("A")
    local capture = ui:capture("mouse", old)
    old:set("selected", true)
    local run = p:play(F.presented(old), { owner = old })
    local stale = p:draw()
    local ghost, canvas = F.departure(old)
    row:reconcile {}
    row:reconcile { F.key("A", face), F.key("exit", ghost) }
    assert(run:status() == "cancelled" and not p:acknowledge(stale))
    assert(not old:alive() and capture:status() == "cancelled")
    local fresh, exit = row:item("A"), row:item("exit")
    local Move = api.tween { property = "offset_x", from = 0, to = 20,
        duration = 0.5, marks = { left = 0.25 } }
    local leaving = p:play(Move { target = exit }, { owner = exit })
    p:advance(0.25)
    local event = p:drain()[1]
    assert(event.target == exit and event.run == leaving and not fresh:property("selected"))
    if inspect then love.graphics.clear(0, 0, 0, 0) end
    p:draw()
    local key, target = ui:hit(1, 1)
    assert(key == "tile" and target == fresh and not ui:hit(21, 1))
    assert(ui:stats().bakes == 2)
    if inspect then
        inspect()
    else
        local draws = love.graphics.draws
        assert(draws[#draws].canvas == canvas and draws[#draws].x == 20)
    end
    p:advance(1)
    assert(leaving:status() == "finished" and fresh:alive())
    row:reconcile { "A" }
    canvas:release()
    ui:release_bakes()
end
