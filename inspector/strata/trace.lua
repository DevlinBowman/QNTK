-- Index journal positions only. Read labels, named inputs, changes and
-- explanations from the current session when their page is opened.
local Diagnostics = require("inspector.strata.diagnostics")
local Rows = require("inspector.inspection.rows")
local Relationships = require("inspector.strata.relationships")
local Outcomes = require("inspector.strata.outcomes")
local Declarations = require("inspector.strata.declarations")
local Packets = require("inspector.strata.packets")
local Trace = {}
Trace.__index = Trace

local function insert(groups,key,position)
    local list = groups[key] or {}
    groups[key] = list
    list[#list+1] = position
end

function Trace.new(session,catalog)
    return setmetatable({session=session,catalog=catalog,applications={},members={},children={},changes={},facts={},labels={},size=0},Trace)
end

function Trace:index()
    local s = self.session
    local size = s:size()
    if size==self.size then return end
    local expired = s:storage().expired
    if size<self.size or expired~=self.expired then
        self.children,self.changes,self.facts,self.applications,self.members,self.size = {},{},{},{},{},0
    end
    local through = math.min(size,self.size+512)
    for pos=self.size+1,through do
        local row = s:entry(pos)
        Packets.index(self,pos,row,insert)
        if row.kind=="fact" and row.parent~=0 then
            Outcomes.index(self,pos,row.parent)
            if s:entry(row.parent).kind~="begin" then insert(self.children,row.parent,pos) end
        else
            insert(self.children,row.parent,pos)
        end
        if row.kind=="write" or row.kind=="create" or row.kind=="remove" then
            insert(self.changes,row.subject,pos)
        end
    end
    self.size,self.expired,self.detail = through,expired,nil
    if through<size then
        local rows = Rows.new("Trace / Reading journal",0)
        rows:add("Indexed",through.." of "..size)
        return rows
    end
end

local function value(item)
    if type(item)=="table" then return #item.." items" end
    return Rows.scalar(item)
end

local function summary(item)
    if item.before~=nil then
        local who = item.subject and "#"..item.subject.."  " or ""
        return who..value(item.before).." → "..value(item.after)
    end
    if item.result~=nil then return "Returned "..value(item.result) end
    if item.reason then return item.reason end
    if item.subject then return "Object #"..item.subject end
    local args = {}
    for _,key in ipairs(Rows.keys(item.inputs or {})) do
        args[#args+1] = key.."="..value(item.inputs[key])
    end
    if #args>0 then return table.concat(args,", ") end
    return "Revision "..item.revision.." · actor "..item.actor
end

function Trace:label(pos)
    local s = self.session
    local row = s:entry(pos)
    if row.kind=="identity" then return pos.." · Expired","Payload retired",{key=pos} end
    local item = s:occurrence(s:event(pos))
    local call = item.kind=="finish" and row.parent or pos
    local text = Outcomes.summary(self,call) or summary(item)
    return pos.." · "..item.kind.." "..item.name,text,{key=pos,entity=item.subject,kind=item.kind}
end

local function explain(self,pos)
    if not self.detail or self.detail.pos~=pos then
        local s = self.session
        local ok,data = pcall(s.explain,s,s:event(pos))
        self.detail = {pos=pos,data=ok and data or {Unavailable="Incomplete retained evidence"}}
    end
    return self.detail.data
end

local function details(self,path,offset,depth)
    local pos,key = path[depth],path[depth+1]
    local s,row = self.session,self.session:entry(pos)
    local title = "Trace / "..pos.." · "..row.kind.." "..row.name
    local rows = Rows.new(title,offset)
    if row.kind=="identity" then
        rows:add("Expired","Payload retired")
    elseif key=="Members" then return Packets.members(self,pos,offset)
    elseif key then
        local data = key=="Explanation" and explain(self,pos) or s:occurrence(s:event(pos))
        local links = Relationships.occurrence(self,data,path,depth)
        return Rows.tree(title.." / "..key,data,path,offset,depth+2,links)
    else
        local item = s:occurrence(s:event(pos))
        Packets.links(self,rows,pos,item)
        if item.program and self.catalog.Definitions[item.name] then
            rows:add("Definition", item.name, Declarations.program(item.name))
        end
        local app = item.application
        if app then rows:add("Application",app.owner.." / "..app.site,Declarations.link(app.owner,app.site)) end
        Outcomes.append(self,rows,row.kind=="finish" and row.parent or pos)
        if item.kind=="fact" then Outcomes.inputs(self,rows,item) end
        rows:add("Occurrence",summary(item),{key="Occurrence",entity=item.subject,kind=item.kind})
        if item.subject then rows:add("Object #"..item.subject,"Strata",{object=item.subject}) end
        rows:add("Explanation","Calls, effects & outcome",{key="Explanation"})
    end
    if row.parent~=0 then
        local name,_,link = self:label(row.parent)
        link.route,link.tab = {row.parent},"trace"
        if row.kind=="fact" and self.facts[row.parent] then
            rows:add(name,Outcomes.summary(self,row.parent),link)
        else
            rows:add("Parent",name,link)
        end
    end
    local children = self.children[pos] or {}
    rows:append(#children,function(i) return self:label(children[i]) end)
    return rows
end

-- A journal entry can be opened directly, without having visited its
-- callers. Walk the retained parent chain independently of click history.
local function event(self,path,offset,first)
    local last = first
    while type(path[last+1])=="number" do last=last+1 end
    local rows = details(self,path,offset,last)
    local chain = {first=first,last=last}
    local pos = path[last]
    while pos>0 and #chain<64 do
        local row = self.session:entry(pos)
        local name = pos.." · "..row.kind.." "..row.name
        local subject = row.subject>0 and (row.kind=="write" or row.kind=="create" or row.kind=="remove") and row.subject
        table.insert(chain,1,{position=pos,name=name,subject=subject or nil,kind=row.kind})
        pos = row.parent
    end
    rows.chain = chain
    return rows
end

function Trace:history(path,offset)
    local progress = self:index()
    if progress then return progress end
    if path[4] then return event(self,path,offset,4) end
    local rows = Rows.new("Object #"..path[2].." / Changes",offset)
    local list = self.changes[path[2]] or {}
    rows:append(#list,function(i) return self:label(list[#list-i+1]) end)
    return rows
end

function Trace:read(path,offset)
    local progress = self:index()
    if progress then return progress end
    local s = self.session
    if path[1]=="Journal" then
        if path[2] then return event(self,path,offset,2) end
        local rows = Rows.new("Trace / Journal · newest first",offset)
        rows:append(self.size,function(i) return self:label(self.size-i+1) end)
        return rows
    end
    if path[1]=="Diagnostics" then
        local data = {}
        while s:diagnostic(#data) do data[#data+1]=s:diagnostic(#data) end
        return Diagnostics.read(self, data, path, offset)
    end
    if path[1] then return event(self,path,offset,1) end
    local rows = Rows.new("Trace / Revision "..s:revision(),offset)
    rows:add("Journal",self.size.." events",{key="Journal"})
    local issue = s:diagnostic()
    if issue then rows:add("Diagnostics",issue.code,{key="Diagnostics"}) end
    local roots = self.children[0] or {}
    if #roots==0 then rows:add("No recorded calls","Waiting for game logic") end
    rows:append(#roots,function(i) return self:label(roots[#roots-i+1]) end)
    return rows
end

return Trace
