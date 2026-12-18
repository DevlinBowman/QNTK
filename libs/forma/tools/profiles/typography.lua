-- Profile identical text populations with live paint, retained pixels,
-- and a single changing label. A sink avoids recording command allocations.
local F = require("forma")
local Fixture = require("tests.support.graphics.text")
local count, depth, target = 0, 0, nil
local targets = {}
local function noop() end
local g = { origin = noop, translate = noop, setColor = noop, setFont = noop, clear = noop,
    setColorMask = noop, setBlendMode = noop, setShader = noop, setStencilTest = noop,
    setScissor = noop, draw = noop, print = function() count = count + 1 end }
love = { graphics = g }
function g.push()
    depth = depth + 1
    targets[depth] = target
end
function g.pop()
    target = targets[depth]
    depth = depth - 1
end
function g.getStackDepth() return depth end
function g.getCanvas() return target end
function g.setCanvas(canvas) target = canvas end
function g.getDPIScale() return 1 end
function g.newCanvas(w, h)
    return { getPixelDimensions = function() return w, h end, release = noop }
end

local function population(font, baked)
    local term = F.span:extend { color = { 1, 1, 0 }, hover = "term" }
    local Body = F.text:extend {
        font = font, width = 132, line_gap = 2,
        annotate = function(_, marks) marks:apply(1, 4, term) end,
    }
    if baked then Body = F.bake(Body) end
    local items = {}
    for i = 1, 120 do items[i] = Body { text = "Gain " .. i .. " points on the next turn." } end
    return F.column { children = items }
end

local function batch(ui, first, n, edit)
    for i = 1, n do
        if edit then first:set("text", "Gain " .. (i % 2 + 1) .. " points on this turn.") end
        ui:draw()
    end
end

local function memory()
    collectgarbage("collect")
    collectgarbage("collect")
    return collectgarbage("count")
end

local function profile(mode)
    local edit = mode == "edit"
    local font = Fixture.font(12)
    local items = population(font, mode ~= "live")
    local before = memory()
    local ui = F.new()
    local start = os.clock()
    local first = ui:mount(items):child(1)
    ui:draw()
    local cold = 1000 * (os.clock() - start)
    local retained = memory() - before
    batch(ui, first, 100, edit)
    local work, stats = F.text_stats(), ui:stats()
    local calls, prints = font.calls, count
    local samples = {}
    for i = 1, 25 do
        start = os.clock()
        batch(ui, first, 40, edit)
        samples[i] = (os.clock() - start) * 1000000 / 40
    end
    table.sort(samples)
    local after = ui:stats()
    assert(depth == 0 and not target and font.calls == calls)
    assert(after.measures - stats.measures == (edit and 1000 or 0))
    for key, value in pairs(F.text_stats()) do assert(work[key] == value) end
    local delta = count - prints
    local heap = memory()
    collectgarbage("stop")
    batch(ui, first, 100, edit)
    local growth = collectgarbage("count") - heap
    collectgarbage("restart")
    print(("%s cold %.2f ms retained %.1f KiB p50 %.2f us p95 %.2f us growth/100 %.1f KiB"):
        format(mode, cold, retained, samples[13], samples[24], growth))
    print("warm prints", delta, "bakes", after.bakes - stats.bakes,
        "replays", after.reuses - stats.reuses, "texels", after.pixels)
    ui:release_bakes()
end

local mode = arg[1] or "baked"
assert(mode == "live" or mode == "baked" or mode == "edit")
profile(mode)
