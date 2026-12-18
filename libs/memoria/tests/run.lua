-- Run the portable storage suite under Lua or LuaJIT without loading an
-- application, native rules engine or filesystem backend.
require("tests.features.records.handles")
require("tests.features.storage.migrations")
require("tests.features.format.payloads")
require("tests.features.storage.concurrency")
require("tests.features.storage.recovery")
require("tests.features.storage.archives")
require("tests.features.storage.versions")

assert(not package.loaded["lua.strata"] and not package.loaded.porta and not package.loaded.forma)
print("Memoria core passed on " .. (jit and jit.version or _VERSION))
