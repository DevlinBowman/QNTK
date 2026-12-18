-- Run each acceptance case twice in plain Lua, sharing only the recorded
-- graphics API. This runner never starts an application or touches a display.
local F = require("forma")
local app = require("tests.fixtures.application")
local graphics = require("tests.fixtures.graphics")
local cases = require("tests.milestone")
require("tests.contracts")()
require("tests.scopes")()
require("tests.buttons")()
require("tests.routing")()
require("tests.standard.drag")()
require("tests.standard.actions")()
require("tests.pixels.motion")()

local function run(name, meter)
    local count = 0
    for key, test in pairs(cases) do
        love = { graphics = graphics(), draw = function() end }
        local ok, problem = xpcall(function() test(meter) end, debug.traceback)
        assert(ok, name .. "." .. key .. ": " .. tostring(problem))
        count = count + 1
    end
    assert(count == 9)
    print(name .. ": " .. count .. " milestone cases passed")
end

run("bundled", F.meter)
run("application", app.meter)

for _, suite in ipairs({ "matrix", "windows", "structure", "phases", "baking", "canvas_clip", "regions", "population", "animation" }) do
    require("tests.layout." .. suite)()
    print("layout " .. suite .. " passed")
end

for _, suite in ipairs({ "measurement", "rich", "population", "ownership", "public" }) do
    require("tests.text." .. suite)()
    print("typography " .. suite .. " passed")
end

for _, suite in ipairs({ "transitions", "reflow", "continuity", "projection", "population" }) do
    require("tests.motion." .. suite)()
    print("motion " .. suite .. " passed")
end

for _, suite in ipairs({ "strike", "groups", "gates", "departure", "contracts", "population" }) do
    local check = require("tests.playback." .. suite)
    for _, api in ipairs({ F, (require("tests.playback.application")) }) do
        love = { graphics = require("tests.fixtures.canvas")() }
        check(api)
    end
    print("playback " .. suite .. " passed for standard and application clips")
end

require("tests.surfaces.contracts")()
print("surface resource and uniform contracts passed")
for _, suite in ipairs({ "resources", "materials", "population" }) do
    local check = require("tests.surfaces." .. suite)
    for _, api in ipairs({ F, (require("tests.surfaces.application")) }) do check(api) end
    print("surface " .. suite .. " passed for standard and application definitions")
end
require("tests.surfaces.sharing")()
require("tests.diagnostics")()
require("tests.feedback")()
require("tests.standard.layout")
require("tests.standard.input")
require("tests.standard.editing")
require("tests.standard.images")
require("tests.standard.controls")
require("tests.standard.choices")
require("tests.standard.containers")
require("tests.standard.feedback")
require("tests.standard.profiles")
require("tests.standard.game")
require("tests.standard.scrolling")
require("tests.pixels.grid")
require("tests.pixels.art")
require("tests.pixels.atlas")
require("tests.arena.regions")
require("tests.arena.board")
require("tests.arena.pieces")
require("tests.pixels.scene")

-- The entire standard suite exercises the independent distribution first.
for name in pairs(package.loaded) do
    assert(not name:match("^forma%.prefabs%."), "unexpected prefab import: "..name)
end
require("tests.prefabs.spatial")()
require("tests.prefabs.motion")()
require("tests.prefabs.catalog")()
require("tests.prefabs.visual")()
require("tests.prefabs.regressions")()
print("Optional spatial and motion prefabs passed")
