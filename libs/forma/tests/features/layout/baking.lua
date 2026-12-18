-- Check a printed face inside a moving layout. Public edits, host movement,
-- external refresh and release should never need a hand-written cache key.
local F = require("forma")
local T = require("tests.support.assertions")
local D = require("tests.support.layouts")
local canvas = require("tests.support.graphics.canvas")

local function faces()
    local g = canvas()
    love.graphics = g
    local Readout = D.readout(F.row)
    local Face = F.bake(Readout):extend { amount = 0.75 }
    assert(Face:describe().baked and not Readout:describe().baked)
    local card = Face { reserve = 0.5 }
    local ui, row = T.mount(F.row { gap = 10, card, card })
    local first = row:child(1)
    assert(row:bounds().width == 506 and g.created == 0)
    ui:draw()
    assert(g.created == 2 and #g.calls == 8 and g.draws[2].x == 258)
    for i = 1, 120 do
        g.translate(1, 0)
        ui:draw()
    end
    assert(#g.calls == 8 and #g.draws == 242 and g.draws[242].x == 378)
    assert(ui:stats().reuses == 240 and ui:stats().solves == 1)
    first:set("reserve", 0.1)
    first:set("reserve", 0.25)
    ui:draw()
    assert(#g.calls == 12 and g.calls[12].width == 20 and g.created == 2)
    first:set("reserve", 0.25)
    row:set("gap", 12)
    ui:draw()
    assert(#g.calls == 12 and g.draws[#g.draws].x == 380)
    first:part("main"):set("width", 100)
    ui:draw()
    assert(g.created == 3 and g.released == 1 and g.draws[#g.draws].x == 320)
    assert(ui:stats().pixels == (188 + 248) * 12 and ui:stats().bakes == 4)
    first:part("main"):invalidate_paint()
    ui:draw()
    assert(ui:stats().bakes == 5 and g.created == 3)
    g.dpi = 2
    ui:draw()
    assert(g.created == 5 and ui:stats().pixels == (188 + 248) * 48)
    ui:release_bakes()
    assert(g.created == g.released and ui:stats().canvases == 0)
    ui:draw()
    ui:mount(D.Small {})
    assert(g.created == g.released and g.created == 7)
end

local function nested()
    local g = canvas()
    love.graphics = g
    local ui, v = T.mount(F.bake(F.row { F.bake(D.Small {}), D.Small {} }))
    ui:draw()
    assert(ui:stats().bakes == 2)
    v:child(2):set("value", 0.25)
    ui:draw()
    assert(ui:stats().bakes == 3 and ui:stats().reuses == 1)
    v:child(1):set("value", 0.5)
    ui:draw()
    assert(ui:stats().bakes == 5)
    v:set("width", 10)
    ui:draw()
    assert(ui:stats().canvases == 1 and g.draws[#g.draws].canvas == g.draws[1].canvas)
end

local function failure()
    local g = canvas()
    love.graphics = g
    local fail = false
    local Visual = F.visual { width = 10, height = 8, draw = function()
        if fail then error("bad print") end
    end }
    local ui, v = T.mount(F.bake(Visual {}))
    ui:draw()
    fail = true
    v:invalidate_paint()
    T.reject(function() ui:draw() end, "bad print")
    assert(g.getStackDepth() == 0 and not g.getCanvas() and #g.draws == 1)
    fail = false
    ui:draw()
    assert(ui:stats().bakes == 2 and g.created == 1 and #g.draws == 2)
end

local function fractional()
    love.graphics = canvas()
    local Box = F.visual { width = 0.1, height = 1, draw = function() end }
    local ui, row = T.mount(F.bake(F.row { width = 0.3, Box {}, Box { width = 0.2 } }))
    ui:draw()
    ui:draw()
    assert(ui:stats().bakes == 1 and ui:stats().reuses == 1)
    row:set("width", 0.299999)
    ui:draw()
    assert(row:explain_bounds().overflow and ui:stats().canvases == 0)
end

local function viewport()
    local g = canvas()
    love.graphics = g
    local clips = 0
    function g.intersectScissor(_, _, w, h)
        assert(w == 20 and h == 20)
        clips = clips + 1
    end
    local Window = F.layout {
        width = 20, height = 20,
        measure = function(m)
            m:measure(1)
            return m.width, m.height
        end,
        arrange = function(a)
            a:clip()
            a:place(1, -5, -5)
        end,
    }
    local ui = T.mount(F.bake(F.row { Window { D.Small {} } }))
    ui:draw()
    ui:draw()
    assert(ui:stats().reuses == 1 and clips == 1)
end

return function()
    viewport()
    fractional()
    faces()
    nested()
    failure()
end
