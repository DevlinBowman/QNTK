-- Navigate the live Strata catalog in both directions and connect a
-- particular application site to its retained invocations in the journal.
local S = require("lua.standard").Symbols
local Rows = require("inspector.inspection.rows")
local Declarations = {}

function Declarations.link(id,site)
    if not id then return end
    local path = {"Declarations",id}
    if site then path[3],path[4]="applications",site end
    return {tab="strata",route=path}
end

local function calls(source,owner,site,offset)
    local trace = source.trace
    local progress = trace:index()
    if progress then return progress end
    local rows = Rows.new(owner.." / "..site.." / History",offset)
    local sites = trace.applications[owner] or {}
    local list = sites[site] or {}
    rows:append(#list,function(i)
        local pos = list[#list-i+1]
        local label,value,link = trace:label(pos)
        link.tab,link.route = "trace",{pos}
        return label,value,link
    end)
    return rows
end

local function references(session,id,record,path,offset)
    local reverse = path[3]=="usedBy"
    local edges = reverse and S.usedBy(session,id) or record.uses
    local rows = Rows.new(id.." / "..path[3],offset)
    rows:append(#edges,function(i)
        local edge = edges[i]
        return edge.id,edge.site,Declarations.link(edge.id)
    end)
    return rows
end

function Declarations.read(source,path,offset)
    local s,id,section,site = source.session,path[2],path[3],path[4]
    if not id then
        local keys = s:record_keys("Symbol")
        local rows = Rows.new("Strata / Declarations",offset)
        rows:append(#keys,function(i) return keys[i],"Inspect",{key=keys[i]} end)
        return rows
    end
    local record = S.describe(s,id)
    if section=="uses" or section=="usedBy" then return references(s,id,record,path,offset) end
    if section=="applications" and path[5]=="History" then return calls(source,id,site,offset) end
    local app = section=="applications" and site and record.applications[site]
    local links = app and #path==4 and {definition=Declarations.link(app.definition)}
    local rows = Rows.tree(id,record,path,offset,3,links)
    if #path==2 then rows:add("usedBy","Find callers",{key="usedBy"}) end
    if app and #path==4 then rows:add("History","Retained calls",{key="History"}) end
    return rows
end

return Declarations
