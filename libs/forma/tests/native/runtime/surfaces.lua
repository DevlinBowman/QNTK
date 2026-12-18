-- Compare premultiplied, padded and nested shader draws against native
-- pixels. Faults must restore every piece of host state used by the effect.
local g = love.graphics
local Tile = require("tests.support.applications.motion").tile
local fragment = [[
extern number amount;
vec4 effect(vec4 tint, Image source, vec2 uv, vec2 screen) {
    vec4 p = Texel(source, uv);
    return vec4(p.r * (1.0 - amount), p.g + p.r * amount, p.b, p.a) * tint;
}
]]

local function check(pixels, scale, x, red, green, alpha)
    local r, v, _, a = pixels:getPixel((x + 5) * scale, 4 * scale)
    assert(math.abs(r - red) < 0.015 and math.abs(v - green) < 0.015 and math.abs(a - alpha) < 0.015,
        ("pixel %d at %dx got %.3f %.3f %.3f"):format(x, scale, r, v, a))
end

local function draw(ui, host, scale)
    local canvas = g.newCanvas(60, 32, { dpiscale = scale })
    g.setCanvas(canvas)
    g.clear(0, 0, 0, 0)
    g.origin()
    g.translate(5, 3)
    g.setColor(1, 0.5, 0, 1)
    ui:draw()
    host(canvas)
    g.setCanvas()
    local pixels = canvas:newImageData()
    canvas:release()
    return pixels
end

local function verify(F, api, host)
    local catalog = F.assets { name = "native" }
    local shader = catalog:shader("tint", { code = fragment })
    local resources = F.resources { graphics = g }
    local ui = F.new { resources = resources }
    local mat = api.material {
        padding = 2, shader = shader, uniforms = function(p, s)
            assert(s.size[1] == 14 * s.dpi and s.size[2] == 12 * s.dpi)
            return { amount = p.progress }
        end,
    }
    local a = F.layer { material = mat, progress = 1, body = F.bake(Tile {}) }
    local b = F.layer { material = mat, progress = 0, opacity = 0.5, body = Tile {} }
    local c = F.layer { material = mat, progress = 0.5, body = b }
    local row = ui:mount(F.row { a, b, c, Tile {} })
    for _, scale in ipairs({ 1, 2 }) do
        local pixels = draw(ui, host, scale)
        check(pixels, scale, -1, 0, 0, 0)
        check(pixels, scale, 1, 0, 1, 1)
        check(pixels, scale, 11, 0.5, 0, 0.5)
        check(pixels, scale, 21, 0.25, 0.25, 0.5)
        check(pixels, scale, 31, 1, 0, 1)
    end
    local before = ui:stats()
    row:child(1):set("progress", 0.5)
    row:child(1):set("offset_x", 2)
    local pixels = draw(ui, host, 2)
    check(pixels, 2, 1, 0, 0, 0)
    check(pixels, 2, 3, 0.5, 0.5, 1)
    assert(ui:stats().bakes == before.bakes and resources:stats().loads == 1)
    local ghost, bitmap = F.departure(row:child(1))
    ui:mount(ghost)
    assert(resources:stats().releases == 1)
    local frozen = draw(ui, host, 2)
    check(frozen, 2, 1, 0.5, 0.5, 1)
    check(frozen, 2, 10, 0, 0, 0)
    assert(not ui:hit(1, 1))
    ui:unmount()
    bitmap:release()
end

local function failure(F, host)
    local canvas = g.newCanvas(60, 32, { dpiscale = 1 })
    local shader = g.newShader(fragment)
    local ui = F.new()
    local effect = F.surface { draw = function()
        g.setShader()
        g.setScissor()
        g.setColor(0, 0, 1, 1)
        g.setCanvas()
        error("material failed")
    end }
    ui:mount(F.layer { material = effect, body = Tile {} })
    g.push("all")
    g.setCanvas(canvas)
    g.setShader(shader)
    g.setScissor(1, 2, 40, 24)
    g.setBlendMode("add", "alphamultiply")
    local ok, reason = pcall(ui.draw, ui)
    assert(not ok and tostring(reason):find("material failed", 1, true))
    host(canvas)
    local x, y, w, h = g.getScissor()
    assert(x == 1 and y == 2 and w == 40 and h == 24)
    local blend, alpha = g.getBlendMode()
    assert(g.getShader() == shader and blend == "add" and alpha == "alphamultiply")
    g.pop()
    ui:unmount()
    shader:release()
    canvas:release()
end

local function sprite(F, host)
    local data = love.image.newImageData(2, 1)
    data:setPixel(0, 0, 1, 0, 0, 1)
    data:setPixel(1, 0, 0, 1, 0, 1)
    local native = { newQuad = g.newQuad, newImage = function() return g.newImage(data) end }
    local assets = F.assets { name = "test" }
    local source = assets:sheet("sheet", {
        image = { path = "fixture", filter_min = "nearest", filter_mag = "nearest" },
        frames = { count = 2, width = 1, height = 1, duration = 0.25 },
    })
    local ui = F.new { resources = F.resources { graphics = native } }
    local Clip = F.layout {
        measure = function(m) m:measure(1) return 6, 8 end,
        arrange = function(a) a:place(1, 0, 0) a:clip() end,
    }
    local fade = F.material { fallback = function() return 0.5 end }
    local icon = F.sprite { source = source, width = 10, height = 8 }
    local root = ui:mount(Clip { F.layer { material = fade, body = icon } })
    local p = F.player(ui)
    p:play(source:clip {} { target = root:child(1):child(1) }, { owner = root })
    check(draw(ui, host, 1), 1, 1, 0.5, 0, 0.5)
    p:advance(0.25)
    local pixels = draw(ui, host, 1)
    check(pixels, 1, 1, 0, 0.5, 0.5)
    check(pixels, 1, 7, 0, 0, 0)
    ui:unmount()
    data:release()
end

return function(F, host)
    for _, api in ipairs({ F, (require("tests.support.applications.surfaces")) }) do verify(F, api, host) end
    failure(F, host)
    sprite(F, host)
end
