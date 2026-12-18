-- Run each acceptance case twice in plain Lua, sharing only the recorded
-- graphics API. This runner never starts an application or touches a display.
local F = require("forma")
local app = require("tests.support.applications.meter")
local graphics = require("tests.support.graphics.recorder")
local cases = require("tests.features.components.meter")
require("tests.features.authoring.contracts")()
require("tests.features.authoring.package_scopes")()
require("tests.features.components.buttons")()
require("tests.features.input.pointer")()
require("tests.features.input.drag")()
require("tests.features.input.actions")()
require("tests.features.pixels.motion")()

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
    require("tests.features.layout." .. suite)()
    print("layout " .. suite .. " passed")
end

for _, suite in ipairs({ "measurement", "rich", "population", "ownership", "public" }) do
    require("tests.features.text." .. suite)()
    print("typography " .. suite .. " passed")
end

for _, suite in ipairs({ "transitions", "reflow", "continuity", "projection", "population" }) do
    require("tests.features.motion." .. suite)()
    print("motion " .. suite .. " passed")
end

for _, suite in ipairs({ "strike", "groups", "gates", "departure", "contracts", "population" }) do
    local check = require("tests.features.playback." .. suite)
    for _, api in ipairs({ F, (require("tests.support.applications.playback")) }) do
        love = { graphics = require("tests.support.graphics.canvas")() }
        check(api)
    end
    print("playback " .. suite .. " passed for standard and application clips")
end

require("tests.features.surfaces.contracts")()
print("surface resource and uniform contracts passed")
for _, suite in ipairs({ "resources", "materials", "population" }) do
    local check = require("tests.features.surfaces." .. suite)
    for _, api in ipairs({ F, (require("tests.support.applications.surfaces")) }) do check(api) end
    print("surface " .. suite .. " passed for standard and application definitions")
end
require("tests.features.surfaces.sharing")()
require("tests.features.runtime.diagnostics")()
require("tests.features.components.button_states")()
require("tests.features.layout.tracks")
require("tests.features.input.devices")
require("tests.features.editing.field")
require("tests.features.assets.images")
require("tests.features.controls.basic")
require("tests.features.controls.choices")
require("tests.features.controls.containers")
require("tests.features.controls.feedback")
require("tests.features.packaging.profiles")
require("tests.features.controls.scrolling")
require("tests.features.pixels.grid")
require("tests.features.pixels.art")
require("tests.features.pixels.atlas")
require("tests.features.arena.regions")
require("tests.features.arena.board")
require("tests.features.arena.pieces")
if arg[1] == "--examples" then
    package.path = package.path .. ";../../?.lua"
    require("tests.integration.switchboard")
    require("tests.integration.lantern_court")
    print("Switchboard and Lantern Court passed")
end

-- The entire standard suite exercises the independent distribution first.
for name in pairs(package.loaded) do
    assert(not name:match("^forma%.prefabs%."), "unexpected prefab import: "..name)
end
require("tests.features.prefabs.spatial")()
require("tests.features.prefabs.motion")()
require("tests.features.prefabs.catalog")()
require("tests.features.prefabs.visual")()
require("tests.features.prefabs.regressions")()
print("Optional spatial and motion prefabs passed")
