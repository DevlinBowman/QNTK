-- Compare a pair of manual M1 mounts with the same path today, then
-- measure retained rows. The graphics sink performs no native or GPU work.
if arg[1] then package.path = arg[1] .. "/?.lua;" .. package.path end
local F = require("forma")
local function noop() end
local depth, calls = 0, 0
local g = {
    getStackDepth = function() return depth end,
    rectangle = function() calls = calls + 1 end,
    translate = noop, setColor = noop,
}
love = { graphics = g }

-- Model the same scoped graphics calls for retained faces without recording
-- a per-frame command log. Pixel storage is outside the Lua heap measurement.
local targets, target = {}, nil
function g.push()
    depth = depth + 1
    targets[depth] = target
end
function g.pop()
    target = targets[depth]
    depth = depth - 1
end
function g.getCanvas() return target end
function g.setCanvas(canvas) target = canvas end
function g.getDPIScale() return 1 end
function g.newCanvas(w, h)
    return { getPixelDimensions = function() return w, h end,
        getDPIScale = g.getDPIScale, release = noop }
end
g.origin, g.setScissor, g.setShader, g.setStencilTest = noop, noop, noop, noop
g.setColorMask, g.setBlendMode, g.clear, g.draw = noop, noop, noop, noop

local Small = F.meter:extend { width = 80, height = 6 }
local first = F.meter { value = 0.75 }
local second = Small { value = 0.5 }

local function manual()
    local left, right = F.new(), F.new()
    left:mount(first)
    right:mount(second)
    return function()
        left:draw()
        g.push()
        g.translate(168, 0)
        right:draw()
        g.pop()
    end
end

local function mounted(declaration, edit)
    return function()
        local ui = F.new()
        local row = ui:mount(declaration)
        return function(i)
            if edit then row:set("spacing", 8 + i % 2) end
            ui:draw()
        end, ui
    end
end

local function frames(draw, count)
    for i = 1, count do draw(i) end
end

local function timing(draw)
    local batches, size = {}, 200
    for i = 1, 25 do
        local start = os.clock()
        frames(draw, size)
        batches[i] = 1000000 * (os.clock() - start) / size
    end
    table.sort(batches)
    return batches[13], batches[24]
end

local function memory()
    collectgarbage("collect")
    collectgarbage("collect")
    return collectgarbage("count")
end

local function allocations(draw)
    local before = memory()
    collectgarbage("stop")
    frames(draw, 1000)
    local growth = collectgarbage("count") - before
    collectgarbage("restart")
    return growth
end

local function profile(label, factory)
    local warm = factory()
    frames(warm, 200)
    local before = memory()
    local draw, ui = factory()
    draw(1)
    local retained = memory() - before
    local cold = ui and ui:stats()
    frames(draw, 200)
    local median, tail = timing(draw)
    local growth = allocations(draw)
    print(("%s p50/p95 %.3f/%.3f us, retained %.1f KiB, growth %.1f KiB"):format(
        label, median, tail, retained, growth))
    if ui then
        local work = ui:stats()
        print(("paints cold/warm %d/%d, canvases %d, pixels %d"):format(
            cold.paints, work.paints - cold.paints, work.canvases, work.pixels))
        print(("visits %d cold M/A %d/%d additional M/A %d/%d"):format(
            cold.visits, cold.measures, cold.arrangements,
            work.measures - cold.measures, work.arrangements - cold.arrangements))
    end
    assert(depth == 0 and calls > 0)
end

profile(F.layout and "M2 manual" or "M1 manual", manual)
if F.layout then
    local D = require("tests.layout.definitions")
    local readout = D.readout(F.row) { amount = 0.75, reserve = 0.5 }
    profile("M2 readout", mounted(readout))
    profile("M2 gap edit", mounted(readout, true))
    local items = {}
    for i = 1, 120 do items[i] = readout end
    local column = F.column { children = items }
    profile("120 live", mounted(column))
    profile("120 static + loop", mounted(F.bake(F.row { column, F.live(second) })))
    for i = 1, 120 do items[i] = F.bake(readout) end
    profile("120 baked", mounted(F.column { children = items }))
end
