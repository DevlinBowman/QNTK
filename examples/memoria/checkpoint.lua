-- Save a pending Strata decision in a dedicated example directory and
-- reopen it on the next launch. Only the application chooses when to save.
local directory, root, library = assert(arg[1]), assert(arg[2]), assert(arg[3])
package.path = root .. "/?.lua;" .. root .. "/?/init.lua;" .. package.path
local Memoria = require("memoria")
local Strata = require("lua.strata")
local store = Memoria.open { location = directory, format = "courier-v1" }
local match = require("memoria.strata")(store, "tutorial")
local fresh = Strata.open(library, dofile("../../examples/strata/courier/game.lua").build())
local resumed, info = match:load(fresh)
if resumed then
    local request = assert(resumed:pending(1))
    print("Resumed generation", info.generation, request.name, #request.choices, "choices")
elseif info.code == "missing" then
    assert(fresh:submit(1, "Dispatch", {3}))
    local saved = assert(match:save(fresh))
    print("Saved generation", saved.generation, saved.size, "checkpoint bytes")
else
    error(tostring(info))
end
