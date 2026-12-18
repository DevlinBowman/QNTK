-- Check transactional failures, external leases, frame mapping and borrowed
-- inputs independently of any particular visual or material convenience.
local F = require("forma")
local T = require("tests.support.assertions")
local graphics = require("tests.support.graphics.surfaces")

local function catalog()
    local assets = F.assets { name = "icons" }
    local source = assets:image("atlas", { path = "A" })
    T.reject(function() assets:image("atlas", { path = "B" }) end, "duplicate")
    local function sheet(f) return assets:sheet("run", { image = source, frames = f }) end
    T.reject(function() sheet { width = 2, height = 2, count = 0 } end, "invalid")
    T.reject(function() sheet { width = 2, height = 2, count = 3, duration = -1 } end, "duration")
    T.reject(function() sheet { width = 2, height = 2, count = 3, pivot = 0 } end, "unsupported")
    local f = { width = 4, height = 4, count = 3, columns = 2, spacing_y = 3,
        duration = 0.25, direction = "pingpong" }
    local run = sheet(f)
    f.count = 8
    run:describe().frames.count = 9
    local clip = run:clip { loop = true }
    for i, frame in ipairs { 1, 2, 3, 2 } do assert(clip:preview((i - 1) / 4).frame == frame) end
    local r = F.resources { graphics = graphics() }
    local item = r:borrow(run)
    assert(item:quad(3).y == 7)
    T.reject(function() item:quad(4) end, "outside")
    item:release()
    T.reject(function() item:get() end, "released")
end

local function replacement()
    local g, assets = graphics(), F.assets { name = "pins" }
    local r = F.resources { graphics = g }
    local source = assets:image("photo", { path = "A" })
    local replacement = assets:image("new", { path = "B" })
    local direct = r:borrow(source)
    local old = direct:get()
    local ui = F.new { resources = r }
    local view = ui:mount(F.bake(F.image { source = source }))
    ui:draw()
    assert(#g.images == 1)
    r:replace(source, replacement)
    ui:draw()
    assert(old == direct:get() and not old.released and direct:revision() == 1)
    assert(view:alive() and r:stats().entries == 2)
    direct:release()
    assert(old.released)
    r:replace(source, replacement)
    ui:draw()
    assert(g.images[2].released and #g.images == 3)
    ui:unmount()
    assert(r:stats().entries == 0)
end

local function rollback()
    local g, assets = graphics(), F.assets { name = "rollback" }
    local r = F.resources { graphics = g }
    local original = assets:image("first", { path = "A" })
    local invalid = assets:image("bad", { path = "B" })
    local Custom = F.visual {
        properties = { source = F.property { type = "image", default = original,
            check = function(value) return F.is_asset(value, "image") end } },
        measure = function(m)
            local object = m:resource(m.props.source)
            assert(m.props.source ~= invalid, "failed measure")
            return object:dimensions()
        end,
        draw = function() end,
    }
    local ui = F.new { resources = r }
    local visit = ui:mount(Custom {})
    ui:draw()
    visit:set("source", invalid)
    T.reject(function() ui:draw() end, "failed measure")
    assert(visit:property("source") == original and not g.images[1].released and g.images[2].released)
    assert(r:stats().borrows == 1)
    ui:unmount()
end

local function subtree()
    local g, art = graphics(), F.assets { name = "roles" }
    local icon = art:image("icon", { path = "A" })
    local alt = art:image("alternative", { path = "B" })
    local r = F.resources { graphics = g }
    local child = r:scope { [icon] = alt }
    local ui = F.new { resources = r }
    local image = F.bake(F.image { source = icon })
    local panel = F.with_resources(F.column { F.key("one", image) }, child)
    local row = ui:mount(F.row { F.key("default", image), F.key("panel", panel) })
    ui:draw()
    local stable = row:item("default")
    local list = row:item("panel")
    list:reconcile { "one", F.key("two", image) }
    ui:draw()
    assert(child:explain(icon).consumers == 2 and #g.images == 2)
    child:replace(icon, icon)
    ui:draw()
    assert(g.images[2].released and not g.images[1].released and #g.images == 2)
    assert(stable:explain_surface().captures == 1)
    row:reconcile { "panel" }
    assert(not g.images[1].released and r:stats().borrows == 2)
    ui:unmount()
    assert(g.images[1].released)
end

local function audio()
    local assets = F.assets { name = "ui" }
    local sound = assets:sound("tick", { path = "tick.ogg" })
    local audio = {}
    function audio.newSource(path, mode)
        assert(path == "tick.ogg" and mode == "static")
        return { play = function() error("unexpected playback") end,
            release = function(self) self.released = true end }
    end
    local resources = F.resources { audio = audio }
    local a, b = resources:borrow(sound), resources:borrow(sound)
    local source = a:get()
    assert(source == b:get() and resources:stats().loads == 1)
    a:release()
    assert(not source.released)
    b:release()
    assert(source.released)
end

local function incomplete()
    local g = graphics()
    local shader = g.newShader("shared")
    local map = F.material { shader = shader, uniforms = function(c)
        if c.progress == 0 then return { value = 1 } end
        return {}
    end }
    local ui, v = T.mount(F.layer { material = map, body = F.meter {} })
    ui:draw()
    v:set("progress", 1)
    T.reject(function() ui:draw() end, "missing uniform")
    assert(not g.shader and not g.getCanvas())
    ui:unmount()
end

return function()
    catalog()
    replacement()
    rollback()
    incomplete()
    audio()
    subtree()
end
