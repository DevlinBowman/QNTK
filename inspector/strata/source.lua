-- Keep trusted reads on the development host. Follow the match's current
-- branch across undo, rollback and restart without extending game controls.
local Rows = require("inspector.inspection.rows")
local Standard = require("inspector.strata.standard")
local Definitions = require("inspector.strata.definitions")
local Trace = require("inspector.strata.trace")
local catalog = require("inspector.strata.catalog")
local objects = require("inspector.strata.objects")
local Declarations = require("inspector.strata.declarations")
local decisions = require("inspector.strata.decisions")
local Configuration = require("inspector.strata.configuration")
local Source = {}
Source.__index = Source

function Source.new()
    return setmetatable({},Source)
end

function Source:attach(session, spec)
    self.names = {}
    self.catalog = catalog(spec)
    self.standalone = session
end

function Source:open(open,game,options)
    local function rules(initial)
        local spec = game.rules(initial)
        self.catalog = catalog(spec)
        return spec
    end
    self.names = game.entityNames or {}
    local hosted = setmetatable({rules=rules},{__index=game})
    local match,why,detail = open(hosted,options)
    if match then self.configuration=Configuration.new(open,game,match.library) end
    self.match = match
    return match,why,detail
end

local function records(session,collections,path,offset)
    local name,key = path[2],path[3]
    local title = "Strata / Records"
    if name then title=title.." / "..name end
    if key then return Rows.tree(title.." / "..key,session:record(name,key),path,offset,4) end
    local keys = name and session:record_keys(name) or collections
    local rows = Rows.new(title,offset)
    rows:append(#keys,function(i)
        return keys[i],name and "Record" or "Collection",{key=keys[i]}
    end)
    return rows
end

local reports = {
    Storage=function(s) return s:storage() end,
    Lookups=function(s) return s:lookup_stats() end,
    Retention=function(s) return s:retention() end,
}

local function strata(self,path,offset)
    local section,s = path[1],self.session
    if section == "Standard" then return Standard.read(self, path, offset) end
    if section == "Definitions" then return Definitions.read(self, path, offset) end
    if section=="Declarations" then return Declarations.read(self,path,offset) end
    if section=="Configuration" then return self.configuration:read(path,offset) end
    if section=="Eligibility" then return decisions(self.match:controls(),path,offset,2) end
    if section=="Records" then return records(s,self.catalog.collections,path,offset) end
    if section=="Objects" then return objects(self,path,offset) end
    if section then
        local data = reports[section] and reports[section](s) or self.catalog[section]
        return Rows.tree("Strata / "..section,data,path,offset,2)
    end
    local rows = Rows.new("Strata / Revision "..s:revision(),offset)
    rows:add("Objects",#self.ids.." live",{key="Objects"})
    for _,name in ipairs({"Fields","Definitions","Rules"}) do
        rows:add(name,#Rows.keys(self.catalog[name]).." declared",{key=name})
    end
    for _,collection in ipairs(self.catalog.collections) do
        if collection=="Symbol" then rows:add("Declarations","Contracts and uses",{key="Declarations"}) end
    end
    if self.configuration then rows:add("Configuration","Isolated opening",{key="Configuration"}) end
    if self.match then rows:add("Eligibility","Participant decisions",{key="Eligibility"}) end
    rows:add("Records",#self.catalog.collections.." collections",{key="Records"})
    for _,name in ipairs({"Storage","Lookups","Retention"}) do
        rows:add(name,"Inspect",{key=name})
    end
    rows:add("Standard", "Browse Strata capabilities", {key = "Standard"})
    return rows
end

-- Resolve static labels from the session's instance records once per match.
-- Explicit game names and mounted UI labels still take precedence.
local function instanceNames(session, names)
    local labels, instances = {}, {}
    for _, key in ipairs(session:record_keys("ThingInstance")) do
        local id = tonumber(key)
        local source = session:record("ThingInstance", key)
        if id and source.concept then
            local group = instances[source.concept] or {}
            table.insert(group, id)
            instances[source.concept] = group

            local row = source.collection and session:record(source.collection, source.key)
            local name = row and type(row.name) == "string" and row.name
            labels[id] = names[id] or name or source.key or source.concept
        end
    end
    for _, group in pairs(instances) do table.sort(group) end
    return setmetatable(labels, {__index = names}), instances
end

function Source:sync()
    local s = self.standalone or self.match.session
    if self.session~=s then
        self.session,self.trace,self.revision,self.branch = s,Trace.new(s,self.catalog),nil,{}
        self.membershipPage = nil
        if s then self.instanceNames, self.instances = instanceNames(s, self.names) end
    end
    return s
end

function Source:objects(s,report)
    if self.revision~=s:revision() then
        self.ids,self.live,self.revision = s:entities(),{},s:revision()
        for index,id in ipairs(self.ids) do self.live[id]=index end
    end
    self.labels,self.nodes = setmetatable({},{__index=self.instanceNames}),{}
    for _,node in ipairs(report and report.nodes or {}) do
        local id,label = node.values.entity,node.values.label
        if id and self.live[id] then
            local items = self.nodes[id] or {}
            self.nodes[id] = items
            items[#items+1] = node
        end
        if id and label and label~="" then self.labels[id]=label end
    end
end

function Source:read(tab,cursor,report,hover)
    local session = self:sync()
    if not session then return Rows.new("Session closed",0) end
    if cursor.branch and cursor.branch~=self.branch then
        cursor.path,cursor.past,cursor.future,cursor.offset,cursor.scroll = {},{},{},0,0
    end
    cursor.branch = self.branch
    self:objects(session,report)
    if tab=="trace" then
        self.trace.labels = self.labels
        local rows = self.trace:read(cursor.path,cursor.offset)
        rows.report.revision = session:revision()
        return rows
    end
    local offset = cursor.offset
    if cursor.path[1]=="Objects" and not cursor.path[2] and hover then
        local index = self.live[hover.values.entity]
        if index then offset=Rows.reveal(offset,index,#self.ids) end
    end
    local rows = strata(self,cursor.path,offset)
    rows.report.revision = session:revision()
    if cursor.path[1]=="Objects" then rows.objectLabel=self.labels[cursor.path[2]] end
    return rows
end

return Source
