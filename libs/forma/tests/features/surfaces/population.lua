-- Compare identical populations behind one static composite and 120
-- separate surfaces. Count the extra pass when one inner sprite changes.
local F = require("forma")
local graphics = require("tests.support.graphics.surfaces")
local Tile = require("tests.support.applications.motion").tile

local function baseline(api, grouped)
    local g = graphics()
    local material = api.material {}
    local items = {}
    for i = 1, 120 do
        local body = Tile {}
        items[i] = grouped and body or F.layer { material = material, body = body }
    end
    local body = F.row { children = items }
    local ui = F.new()
    local root = ui:mount(grouped and F.layer { material = material, body = body } or body)
    ui:draw()
    local start = ui:stats()
    local count = grouped and 1 or 120
    assert(start.bakes == count and start.pixels == 9600 and start.paints == 120)
    for _ = 1, 120 do ui:draw() end
    local idle = ui:stats()
    assert(idle.bakes == count and idle.paints == 120 and idle.solves == start.solves)
    assert(idle.composites - start.composites == count * 120 and #g.draws == count * 121)
    local target = grouped and root:child(1):child(60) or root:child(60):child(1)
    target:set("selected", true)
    ui:draw()
    assert(ui:stats().paints - idle.paints == (grouped and 120 or 1))
    assert(ui:stats().bakes == count + 1 and ui:stats().peak_pixels == 9600)
    ui:unmount()
    assert(g.released == count)
end

local function mixed(api)
    local g = graphics()
    local art = F.assets { name = "sprites" }
    local sheet = art:sheet("tiles", { image = { path = "tiles" },
        frames = { width = 10, height = 8, count = 4, duration = 0.25 } })
    local r = F.resources { graphics = g }
    local ui = F.new { resources = r }
    local items = {}
    for i = 1, 120 do items[i] = F.bake(api.sprite { source = sheet }) end
    local group = ui:mount(F.layer { material = api.material {}, body = F.row { children = items } })
    local sprite = group:child(1):child(60)
    local p = F.player(ui)
    local playing = p:play(sheet:clip { loop = true } { target = sprite }, { owner = group })
    p:draw()
    local before = ui:stats()
    for _ = 1, 120 do
        p:advance(1 / 120)
        p:draw()
    end
    assert(before.paints == 120 and before.bakes == 121 and before.pixels == 19200)
    local now = ui:stats()
    assert(now.paints == 124 and now.bakes == 129 and now.measures == before.measures)
    assert(now.composites - before.composites == 120 + 4 * 120)
    assert(#g.images == 1 and #g.regions == 4 and r:stats().borrows == 120)
    assert(playing:cancel())
    local departure, canvas = F.departure(group)
    assert(ui:stats().snapshots == 1 and ui:stats().peak_pixels == 28800)
    local ghost = ui:mount(departure)
    ui:draw()
    assert(ghost:alive() and r:stats().borrows == 0 and g.images[1].released)
    assert(not canvas.released and not ui:hit(1, 1))
    ui:unmount()
    canvas:release()
    assert(g.created == g.released)
end

return function(api)
    baseline(api, true)
    baseline(api, false)
    mixed(api)
end
