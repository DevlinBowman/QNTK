-- Resolve the authored part of a qualified name using its actual catalog
-- destination. A matching word in prose or a generated suffix is not a symbol.
local Symbols = {}

local function declaration(catalog, id, field)
    local origin = catalog.origins[id]
    local owner = origin and origin.owner
    local root = owner and catalog.origins[owner] or origin
    if root and root.native then
        local authored = root.authored and root.authored[field or origin.name]
        return authored or root.name
    end
    return catalog.references[id]
end

local function resolve(catalog, section, key)
    if section == "Declarations" then return declaration(catalog, key) end
    if section ~= "Fields" and section ~= "Definitions" then return end

    local item = catalog[section][key]
    if not item then return end
    local field = section == "Fields" and key or nil
    return declaration(catalog, item.zone or item.generatedBy or item.declaration, field)
end

-- A qualified ID can include a native kind before the authored path
-- and a generated suffix after it.
local function span(text, name, qualified)
    if not name then return end
    local start = 1
    if qualified then
        local dot = text:find(".", 1, true)
        if not dot then return end
        start = dot + 1
    end
    local last = start + #name - 1
    if text:sub(start, last) ~= name then return end
    if last < #text and text:sub(last + 1, last + 1) ~= "." then return end
    return {start, last}
end

local function valueSpan(row, name, qualified)
    local prefix = row.value:match("^.* · ()") or 1
    local value = row.value:sub(prefix)
    local mark = span(value, name, qualified)
    if mark then return {prefix + mark[1] - 1, prefix + mark[2] - 1} end
end

function Symbols.title(page, text)
    local section, key = page.path[1], page.path[2]
    if not page.source.catalog or type(key) ~= "string" then return end
    local name = resolve(page.source.catalog, section, key)
    local mark = span(key, name, section == "Declarations")
    if not mark then return end
    local at = text:find(key, 1, true)
    if at then return {at + mark[1] - 1, at + mark[2] - 1} end
end

function Symbols.mark(page, row)
    local catalog, path = page.source.catalog, page.path
    local section, key = path[1], path[2]
    local route = row.link and row.link.route
    if not key and row.link then
        local name = resolve(catalog, section, row.link.key)
        row.labelMark = span(row.label, name, section == "Declarations")
        if name and row.owner then
            local at = row.value:find(row.owner, 1, true)
            local mark = span(row.owner, declaration(catalog, row.owner), true)
            if at and mark then row.valueMark = {at + mark[1] - 1, at + mark[2] - 1} end
        end
    elseif section == "Objects" and #path == 2 and catalog.Fields[row.label] and not route then
        row.labelMark = span(row.label, resolve(catalog, "Fields", row.label))
    elseif section == "Declarations" and path[3] == "contract" and path[4] == "fields" and #path == 4 then
        local origin = catalog.origins[key]
        if origin and origin.properties and origin.properties[row.label] then
            row.labelMark = {1, #row.label}
        end
    elseif route then
        local name = resolve(catalog, route[1], route[2])
        if row.label == route[2] then
            row.labelMark = span(row.label, name, route[1] == "Declarations")
        end
        row.valueMark = valueSpan(row, name, row.value == route[2] and route[1] == "Declarations")
    elseif section == "Declarations" and #path == 2 and (row.label == "id" or row.label == "name") then
        row.valueMark = valueSpan(row, declaration(catalog, key), row.label == "id")
    end
end

return Symbols
