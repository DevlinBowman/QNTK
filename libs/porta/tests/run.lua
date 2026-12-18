-- Run all standalone Porta features against a local provider. The optional
-- Forma and Strata adapters have separate integration checks.
require("tests.features.client.controls")
require("tests.features.client.scope")
require("tests.features.authority.lifecycle")
require("tests.features.client.delivery")
require("tests.features.transport.recording")
require("tests.features.authority.participants")
require("tests.features.client.synchronization")
require("tests.features.hosting.policies")
require("tests.features.hosting.recovery")
require("tests.features.hosting.rooms")
require("tests.features.hosting.projections")
require("tests.features.network.discovery")

assert(not package.loaded["lua.player"] and not package.loaded.forma)
print("Porta isolation, lifecycle, receipts, delayed previews and recording passed")
