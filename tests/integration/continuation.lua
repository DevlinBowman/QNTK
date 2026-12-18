-- Check a pending choice across storage, fresh player bindings and UI remount.
-- The Courier rulebook owns delivery and the application owns the lifecycle.
local library = assert(arg[1], "pass the path to the Strata shared library")
package.path = "./libs/strata/?.lua;./libs/strata/?/init.lua;./libs/porta/?.lua;./libs/forma/?.lua;./libs/memoria/?.lua;" .. package.path
local Strata = require("lua.strata")
local Courier = require("examples.strata.courier.game")
local Porta = require("porta")
local Memoria = require("memoria")
local checkpoint = require("memoria.strata")
local screen = require("tests.integration.screen")

local function mount(match)
    local surface = {
        disclosure = "legal",
        candidates = { { command = "Dispatch", args = { 3 } } },
        describe = function(id) return { name = "Depot " .. id } end,
    }
    local host = Porta.create {
        game = { session = match, surface = surface },
        players = { Porta.human(), Porta.human() },
    }
    local player = host:client(1)
    return host, player, screen(player)
end

local function begin(saved)
    local match = Strata.open(library, Courier.build())
    local host, player, ui = mount(match)
    ui.click()
    assert(player:decision().state.request)
    assert(not host:client(2):decision().state.request)
    assert(saved:save(match))
    ui.close()
    host:close()
    assert(not player:view())
    return match:save()
end

local function resume(saved, expected)
    local match = assert(saved:load(Strata.open(library, Courier.build())))
    assert(match:save() == expected)
    local host, player, ui = mount(match)
    local choice = player:decision().answers[1]
    assert(choice.data.name == "Depot 4")
    assert(player:preview(choice) and match:save() == expected)
    ui.click()
    assert(match:get(3, "carrier") == 4 and match:get(1, "credit") == 1)
    assert(#match:events("Delivered") == 1)
    assert(match:save() == match:replay():save())
    ui.close()
    host:close()
end

local store = Memoria.open { backend = Memoria.memory(), format = "courier-v1" }
local saved = checkpoint(store, "delivery")
resume(saved, begin(saved))
print("Pending choice, private view, remount, delivery and replay passed")
