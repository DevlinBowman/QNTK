-- A filtered menu and a movable baked tile share one shader. Verify
-- outer-only invalidation, failure isolation, fallbacks and real work.
local F = require("forma")
local T = require("tests.support.assertions")
local Tile = require("tests.support.applications.motion").tile
local graphics = require("tests.support.graphics.surfaces")

local function uniforms(c, surface)
    return { value = c.progress, size = surface.size }
end

local function siblings(api)
    local g = graphics()
    local shader = g.newShader("shared")
    local effect = api.material { shader = shader, uniforms = uniforms, padding = 2 }
    local function tile(progress)
        return F.layer { material = effect, progress = progress, body = F.bake(Tile {}) }
    end
    local ui, row = T.mount(F.row { tile(0.25), tile(0.75), F.bake(Tile {}) })
    ui:draw()
    assert(g.samples[1].value == 0.25 and g.samples[2].value == 0.75 and not g.samples[3].shader)
    assert(shader.sends == 4 and shader.size[1] == 14 and g.draws[1].x == -2)
    assert(g.created == 3 and ui:stats().pixels == 14 * 12 * 2 + 80)
    local first = row:child(1)
    first:set("offset_y", 20)
    first:set("progress", 0.5)
    ui:draw()
    assert(g.samples[4].value == 0.5 and g.samples[5].value == 0.75)
    assert(ui:stats().bakes == 3 and ui:stats().paints == 3 and ui:stats().passes == 4)
    assert(ui:hit(1, 21) == "tile" and not ui:hit(1, 1))
    local picks = ui:stats().picks
    first:set("progress", 0.7)
    ui:draw()
    assert(ui:hit(1, 21) == "tile" and ui:stats().picks == picks)
    local source = first:explain_surface()
    assert(source.material == effect and source.captures == 1 and source.composites == 3)
    assert(source.padding == 2 and source.pixels == 168 and source.owns)
    g.dpi = 2
    ui:draw()
    assert(shader.size[1] == 28 and shader.size[2] == 24 and g.released == 3)
    assert(ui:stats().bakes == 6 and ui:stats().pixels == 4 * (14 * 12 * 2 + 80))
    ui:unmount()
    assert(g.released == 6 and not shader.released)
end

local function nested(api)
    local g = graphics()
    local material = api.material { shader = g.newShader("menu"), uniforms = uniforms }
    local row = F.row {
        F.key("inner", F.layer { material = material, body = Tile {} }),
        F.key("fixed", F.bake(Tile {})),
    }
    local ui, menu = T.mount(F.layer { material = material, body = row })
    ui:draw()
    local list = menu:child(1)
    local inner = list:item("inner")
    assert(ui:stats().bakes == 3 and ui:stats().paints == 2)
    menu:set("progress", 0.2)
    ui:draw()
    assert(ui:stats().bakes == 3 and #g.draws == 4)
    inner:set("progress", 0.8)
    ui:draw()
    assert(ui:stats().bakes == 4 and ui:stats().paints == 2 and g.samples[5].value == 0.8)
    inner:child(1):set("selected", true)
    ui:draw()
    assert(ui:stats().bakes == 6 and ui:stats().paints == 3)
    list:reconcile { "fixed", F.key("moving", F.live(Tile {})), "inner" }
    ui:draw()
    ui:draw()
    assert(ui:stats().paints == 5 and ui:stats().bakes == 8)
    list:reconcile { "inner", "fixed" }
    ui:draw()
    ui:draw()
    assert(ui:stats().bakes == 9 and ui:stats().paints == 5)
    ui:unmount()
    assert(g.created == g.released)
end

local function failure(api)
    local g, broken = graphics(), true
    local host = g.newShader("host")
    local canvas = g.newCanvas(40, 20, { dpiscale = 1 })
    g.setCanvas(canvas)
    g.translate(2, 3)
    g.setShader(host)
    local function restored()
        local x, y = g.transformPoint(0, 0)
        assert(g.shader == host and g.getCanvas() == canvas and x == 2 and y == 3 and g.getStackDepth() == 0)
    end
    local bad = F.visual { width = 10, height = 5, draw = function()
        if broken then g.push("all") error("painter failed") end
    end }
    local material = api.material { shader = g.newShader("effect"), uniforms = function(c, s)
        assert(c.progress == 0, "uniform failure")
        return uniforms(c, s)
    end }
    local ui, root = T.mount(F.layer { material = material, body = bad {} })
    T.reject(function() ui:draw() end, "painter failed")
    restored()
    broken = false
    root:set("progress", 1)
    T.reject(function() ui:draw() end, "uniform failure")
    restored()
    root:set("progress", 0)
    ui:draw()
    restored()
    assert(ui:stats().bakes == 1 and ui:stats().paints == 2)
    ui:unmount()
end

local function optional(api)
    local g = graphics()
    local catalog = F.assets { name = "shaders" }
    local missing = catalog:shader("optional", { code = "missing", optional = true })
    local r = F.resources { graphics = g }
    local ui = F.new { resources = r }
    local effect = api.material { shader = missing, uniforms = uniforms,
        fallback = function(p) return 1 - p.progress end }
    local layer = ui:mount(F.layer { material = effect, body = Tile {}, hit = "none" })
    local player = F.player(ui)
    local Fade = F.tween { property = "progress", from = 0, to = 1, duration = 1 }
    local run = player:play(Fade { target = layer }, { owner = layer })
    player:advance(0.25)
    player:draw()
    player:draw()
    assert(g.compiles == 1 and g.samples[2].alpha == 0.75 and not ui:hit(1, 1))
    r:replace(missing, catalog:shader("working", { code = "ok" }))
    player:advance(0.75)
    player:draw()
    assert(g.samples[3].value == 1 and ui:stats().bakes == 1 and run:status() == "finished")
    ui:unmount()
    assert(r:stats().borrows == 0)
end

return function(api)
    siblings(api)
    nested(api)
    failure(api)
    optional(api)
end
