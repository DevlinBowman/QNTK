-- Keep provenance visible in compact lists without changing keys or
-- destinations. Only the displayed value is decorated.
local Symbols = require("inspector.terminal.symbols")

local function nativeBase(row, source)
    row.tone = "base"
    row.value = "User · " .. source.native
    row.valueMark = {#row.value - #source.native + 1, #row.value, tone = "accent"}
end

local function declaration(catalog, row)
    local source = catalog.origins[row.link.key]
    if row.value == "Unresolved" then
        row.tone = "error"
        if catalog.references[row.link.key] then row.value = "User reference · Unresolved" end
        return
    end
    if row.link.parent then
        row.indent = 3
        row.value = "Generated"
        row.tone = "link"
    elseif source and source.native then
        nativeBase(row, source)
    elseif catalog.references[row.link.key] then
        row.tone = "number"
        row.value = "User reference · " .. row.value
    else
        row.value = "Unknown · " .. row.value
    end
end

local function option(catalog, id, row)
    local source = catalog.origins[id]
    if not source or not source.supplied then return end
    local key = row.label
    local origin = "Native"
    row.tone = "accent"
    if source.supplied[key] then
        origin, row.tone = "User", "number"
    elseif source.generated[key] then
        origin, row.tone = "Generated", "link"
    end
    row.value = origin .. " · " .. row.value
end

return function(page, row)
    local catalog, path = page.source.catalog, page.path
    if not catalog or page.tab ~= "strata" then return end
    if path[1] == "Standard" then
        if row.link and row.link.route[1] == "Declarations" then row.tone = "accent" end
    elseif path[1] == "Declarations" then
        if #path == 1 then declaration(catalog, row) end
        if #path == 2 and row.label == "Native" then row.tone = "accent" end
        if #path == 3 and path[3] == "contract" then option(catalog, path[2], row) end
    elseif path[1] == "Definitions" and #path == 1 then
        local def = catalog.Definitions[row.link.key]
        local owner = def.zone or def.generatedBy or def.action
        local source = catalog.origins[def.declaration]
        if def.origin then
            row.tone = "link"
            row.owner = def.zone or def.generatedBy
            row.value = "Generated · " .. def.kind .. " · " .. owner
        elseif source and source.native and source.name == row.link.key then
            nativeBase(row, source)
        else
            row.value = "Unknown · " .. row.value
        end
    elseif path[1] == "Fields" and #path == 1 then
        local field = catalog.Fields[row.link.key]
        row.owner = field.zone or field.generatedBy
        local origin = row.owner and "Generated · " .. row.owner or "Unknown"
        row.value = origin .. " · " .. field.type
    end
    Symbols.mark(page, row)
end
