-- Pack independently encoded sections into one deterministic payload.
-- The containing record supplies a single generation, checksum and recovery point.
local Codec = require("memoria.records.codec")
local Issue = require("memoria.issue")
local Sections = {}
Sections.__index = Sections
local signature = "Sections/1\n"

function Sections.new(codecs)
    local members, order = {}, {}
    for name, codec in pairs(codecs) do
        assert(type(name) == "string" and name:match("^[a-z][a-z0-9_]*$") and #name <= 80,
            "Expected a short lower-case section name")
        Codec.check(codec)
        members[name] = codec
        order[#order + 1] = name
    end
    assert(#order > 0, "Supply at least one section")
    table.sort(order)
    return setmetatable({ members = members, order = order }, Sections)
end

function Sections:pack(values)
    local parts = { signature }
    for _, name in ipairs(self.order) do
        local bytes = values[name]
        if bytes then
            parts[#parts + 1] = name .. " " .. #bytes .. "\n"
            parts[#parts + 1] = bytes
        end
    end
    return table.concat(parts)
end

function Sections:unpack(bytes)
    if bytes:sub(1, #signature) ~= signature then Issue.raise("version", "Unsupported section format") end
    local encoded, start = {}, #signature + 1
    while start <= #bytes do
        local stop = bytes:find("\n", start, true)
        if not stop or stop - start > 100 then Issue.raise("codec", "Malformed section header") end
        local name, size = bytes:sub(start, stop - 1):match("^([a-z][a-z0-9_]*) (%d+)$")
        if not name or not self.members[name] or encoded[name] then
            Issue.raise("codec", "Unknown or duplicate section")
        end
        local last = stop + tonumber(size)
        if last > #bytes then Issue.raise("length", "Incomplete section " .. name) end
        encoded[name] = bytes:sub(stop + 1, last)
        start = last + 1
    end
    return encoded
end

function Sections:decode(encoded)
    local result = {}
    for name, bytes in pairs(encoded) do
        result[name] = Codec.decode(self.members[name], bytes, name)
    end
    return result
end

function Sections:merge(current, changes)
    if type(changes) ~= "table" or not next(changes) then Issue.raise("invalid", "Supply changed sections") end
    local candidate = {}
    for name, bytes in pairs(current) do candidate[name] = bytes end
    for name, value in pairs(changes) do
        if not self.members[name] then Issue.raise("invalid", "Undeclared section " .. tostring(name)) end
        candidate[name] = Codec.encode(self.members[name], value, name)
    end
    return candidate
end

return Sections
