-- Read the actual catalog produced before admission failed. A draft has
-- declarations and compiler findings, but no runtime values or history.
local Rows = require("inspector.inspection.rows")
local Standard = require("inspector.strata.standard")
local Diagnostics = require("inspector.strata.diagnostics")
local Definitions = require("inspector.strata.definitions")
local Declarations = require("inspector.strata.declarations")
local catalog = require("inspector.strata.catalog")
local Draft = {}
Draft.__index = Draft

function Draft.new(spec, errors)
    local self = setmetatable({errors = errors, records = {}, issues = {}}, Draft)
    if spec then
        self.records = spec.records or {}
        local ok, data = pcall(catalog, spec)
        if ok then self.catalog = data end
    end

    for index, issue in ipairs(errors) do
        if issue.code == "compile.unknown_definition" and issue.role == "concept" then
            self.issues[issue.constraint] = index
        end
    end
    return self
end

function Draft:record(collection, key)
    return self.records[collection][key]
end

function Draft:record_keys(collection)
    return Rows.keys(self.records[collection])
end

function Draft:read(tab, cursor)
    local path, offset = cursor.path, cursor.offset
    local section = path[1]
    if section == "Standard" then return Standard.read(self, path, offset) end
    if section == "Definitions" then return Definitions.read(self, path, offset) end
    if section == "Declarations" then return Declarations.read(self, path, offset) end
    if section == "Diagnostics" then return Diagnostics.read(self, self.errors, path, offset) end

    if section then return Rows.tree(section, self.catalog[section], path, offset, 2) end

    local rows = Rows.new("Strata / Draft", offset)
    if #self.errors > 0 then rows:add("Diagnostics", #self.errors .. " errors", {key = "Diagnostics"}) end
    if self.records.Symbol then
        rows:add("Declarations", "Contracts and uses", {key = "Declarations"})
    end
    if self.catalog then
        for _, key in ipairs({"Definitions", "Fields", "Rules"}) do
            rows:add(key, #Rows.keys(self.catalog[key]) .. " declared", {key = key})
        end
    end
    rows:add("Standard", "Browse Strata capabilities", {key = "Standard"})
    return rows
end

return Draft
