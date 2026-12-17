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

-- Each source tag names its exact reader and a direct conversion to the
-- current game. Only the reader chosen by the saved envelope is opened.
local function migrations(save,open)
    if not save.migrations then return end
    local handlers = {}
    for format,step in pairs(save.migrations) do
        assert(type(format)=="string" and format~=save.format,"expected a distinct source format")
        assert(type(step.rules)=="function" and type(step.convert)=="function",
            "supply rules and convert for "..format)
        handlers[format] = {open=function() return open(step.rules) end,convert=step.convert}
    end
    return handlers
end

function Storage.resume(saved,game,open,prepare)
    local fresh = open(game.rules)
    if not saved then return fresh end
    local restored,info = saved:load(fresh,migrations(game.save,open),prepare)
    if restored then return restored end
    if info.code=="missing" then return fresh end
    return nil,info.code,info.message
end

function Storage.write(saved,session)
    if not saved then return true end
    local receipt,issue = saved:save(session)
    if not receipt then return nil,issue.code end
    return true
end

return Storage
