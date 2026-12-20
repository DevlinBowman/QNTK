-- Bind ordered content files through Strata's own catalog. Preserve missing
-- references for the compiler instead of silently omitting a nil table field.
local Std = require("lua.standard")

local function references(catalog)
    return setmetatable({}, {__index = function(_, name)
        local existing = catalog.ids["Concept." .. name]
        if existing then return existing end

        local missing = Std.Symbol("Concept", name)
        catalog:declare(missing)
        return missing
    end})
end

local function instantiate(setup, concepts, definitions)
    local catalog, create = definitions:creation()
    if setup ~= nil then assert(loadfile(setup))(concepts, create) end
    return catalog:finish()
end

return function(files)
    return function()
        local catalog = Std.Catalog()
        local definitions = Std.Definitions()
        local concepts = references(catalog)
        for _, file in ipairs(files) do
            local entries = assert(loadfile(file))(concepts)
            catalog:declareAll(definitions:defineAll(entries))
        end
        definitions:declare(catalog)

        -- Only a declarations-only check needs a validation subject.
        local entities = instantiate(files.setup, concepts, definitions)
        local declarationsOnly = files.setup == nil and #entities == 0
        if declarationsOnly then entities = {{id = 1}} end

        local spec = catalog:compile(Std.Compose({entities = entities}, definitions:library()))
        spec.declarationsOnly = declarationsOnly
        return spec
    end
end
