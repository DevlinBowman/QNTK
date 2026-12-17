-- Interpret an optional save declaration. Only a missing record permits
-- starting fresh. Compatibility, generation checks and bytes stay in Memoria.
local Storage = {}

function Storage.open(save,options)
    if not save then return end
    assert(options.backend or options.location,"supply a save directory or a Memoria backend")
    local store = require("memoria").open {
        backend=options.backend,
        location=options.location,
        format=assert(save.format,"supply a save format"),
    }
    return require("memoria.strata")(store,assert(save.name,"supply a save name"))
end

function Storage.resume(saved,fresh)
    if not saved then return fresh end
    local restored,info = saved:load(fresh)
    if restored then return restored end
    if info.code=="missing" then return fresh end
    return nil,info.code
end

function Storage.write(saved,session)
    if not saved then return true end
    local receipt,issue = saved:save(session)
    if not receipt then return nil,issue.code end
    return true
end

return Storage
