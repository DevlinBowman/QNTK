-- Normalize ordered children once and derive exported names from that order.
-- Layouts are transparent to a containing component's public part scope.
local Handles = require("forma.foundation.handles")
local Structure = { methods = {} }
Structure.declaration, Structure.declared = Handles.family("Forma declaration", Structure.methods)
local part, named = Handles.family("Forma part")

function Structure.key(key, handle)
    assert(type(key) == "string" and key ~= "", "expected a nonempty visit key")
    return part { key = key, node = assert(Structure.declared(handle), key .. " expects a declaration") }
end

function Structure.part(name, handle, slot)
    assert(type(name) == "string" and name ~= "", "expected a part name")
    return part { name = name, slot = slot, node = assert(Structure.declared(handle), name .. " expects a declaration") }
end

function Structure.child(value, path)
    if named(value) then return named(value) end
    return { node = assert(Structure.declared(value), path .. " expects a declaration or part") }
end

function Structure.ordered(items, path, existing)
    assert(type(items) == "table" and not getmetatable(items), path .. " expects an array")
    local count, children = 0, {}
    for index, item in pairs(items) do
        assert(type(index) == "number" and index >= 1 and index % 1 == 0,
            path .. " invalid ordinal " .. tostring(index))
        count = count + 1
        if existing and type(item) == "string" then
            local child = assert(existing[item], path .. " unknown key " .. item)
            children[index] = { key = item, node = child.node }
        else
            children[index] = Structure.child(item, path .. "[" .. index .. "]")
        end
    end
    for i = 1, count do assert(children[i], path .. " missing child " .. i) end
    return children
end

function Structure.keyed(children, path)
    local seen = {}
    for _, child in ipairs(children) do
        assert(child.key, path .. " expects keyed children")
        assert(not seen[child.key], path .. " duplicate key " .. child.key)
        seen[child.key] = true
    end
    return true
end

function Structure.split(fields, path)
    local values, items = {}, {}
    for key, value in pairs(fields) do
        if type(key) == "number" then items[key] = value
        elseif key ~= "children" then values[key] = value end
    end
    if fields.children ~= nil then
        assert(not next(items), path .. " cannot mix positional children and children=")
        items = fields.children
    elseif not next(items) then
        return values
    end
    return values, Structure.ordered(items, path .. ".children")
end

function Structure.layout(node, fields, path)
    local keyed = node.keyed
    if fields.keyed ~= nil then
        assert(fields.keyed == true and not node.populate, path .. " expects a keyed layout")
        keyed = true
    end
    local values, children = Structure.split(fields, path)
    values.keyed = nil
    if node.projected and values.body ~= nil then
        assert(not children, path .. " cannot mix body and children")
        children = { Structure.child(values.body, path .. ".body") }
        values.body = nil
    end
    assert(not children or not node.populate, path .. " already supplies its children")
    children = children or node.children
    if keyed or children[1] and children[1].key then
        Structure.keyed(children, path)
        keyed = true
    else
        for _, entry in ipairs(children) do assert(not entry.key, path .. " cannot mix keyed children") end
    end
    return values, children, keyed
end

function Structure.walk(node, path, visit, names_only)
    for index, child in ipairs(node.children) do
        local suffix = child.name and ".parts." .. child.name or ".children[" .. index .. "]"
        local place = path .. suffix
        visit(child, place)
        if child.node.kind == "layout" and not (names_only and child.key) then
            Structure.walk(child.node, place, visit, names_only)
        end
    end
end

function Structure.check_names(node, path)
    local seen = {}
    Structure.walk(node, path, function(child, place)
        if child.name then
            assert(not seen[child.name], place .. " duplicate public part " .. child.name)
            seen[child.name] = true
        end
    end, true)
end

return Structure
