-- Publish the store constructor and in-memory backend. Disk access and
-- the optional Strata adapter stay unloaded until the caller requests them.
return {
    open = require("memoria.storage.store"),
    memory = require("memoria.backends.memory"),
}
